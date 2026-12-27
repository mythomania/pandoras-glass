-- What is different between two texts, by lines and by words within them.
--
--   difference.new(before, after, how) -> work. before, after: text.pieces. how: ignores_space: lines that only differ in whitespace count as equal
--   work:step(lines) -> whether it is done. Does about as much work as reading that many lines, so that it can run in slices between frames
--   work.regions: once done, the Regions, in order. Between them, both texts have the same lines
--   difference.replaced(regions, before, after, from, to, length, how) -> the Regions once the bytes from `from` to `to` of what `after` was have become `length` bytes. after: as it is now.
--     Only compares the lines around the edit, so the result isn't always the shortest one
--     most: if more bytes than this would have to be compared, on both sides together, they become one region instead, and the second result is true. nil: any number is compared
--   difference.words(before, after) -> removed, added: the ranges of bytes that differ, by words; nil if the two have too little in common, or are too long
--
-- Region: whole lines, as bytes from 0 and before `to`. One of its two ranges can be empty.
--
-- Lines that occur once in both texts are matched first (patience diff, Bram Cohen); what is between them is compared by E. W. Myers, An O(ND) difference algorithm and its variations, 1986, in
-- linear space. Where more than MOST lines differ between two matches, everything there counts as changed, so time never grows with the square of the text.
local pieces = require("text.pieces")

local M = {}

local floor, max, min = math.floor, math.max, math.min

local MOST = 1024
-- How often lines are matched that only occur once within what is between two others.
local DEEPEST = 8
-- What words are compared in, at most, in bytes; and which part of the longer one has to be the same.
M.MOST_WORDS = 65536
local LEAST_SAME = 0.3
-- What is read of a text at once.
local WINDOW = 65536

--: Region = { from_before = Number, to_before = Number, from_after = Number, to_after = Number }
--: How = { ignores_space = Boolean }
--: Range = { from_byte = Number, to_byte = Number }
-- Both from the first line to before the last one, counted from 1.
--: Span = { a = Number, a_end = Number, b = Number, b_end = Number, depth = Number }
--: Ids = List(Number)
--: Known = { count = Number, ids = Map(String, Number) }
-- starts: where each line starts, and at the end where the last one ends.
--: Side = { content = pieces.Pieces, at = Number, finish = Number, rest = String, ids = Ids, starts = List(Number) }

-- Two lists of numbers ------------------------------------------------------------------------

-- Where the shortest way from one end to the other crosses its middle, or nil if it has more than MOST steps on each side.
local function middle(a, b, span)
	--: is(a, Ids); is(b, Ids); is(span, Span)
	local n, m = span.a_end - span.a, span.b_end - span.b
	local a0, b0, delta = span.a - 1, span.b - 1, n - m
	local is_odd = delta % 2 ~= 0
	local forth, back = { [1] = 0 }, { [1] = 0 } --: is(forth, Map(Number, Number)); is(back, Map(Number, Number))
	for d = 0, min(MOST, floor((n + m + 1) / 2)) do
		for k = -d, d, 2 do
			local x = 0
			if k == -d or k ~= d and (forth[k - 1] or 0) < (forth[k + 1] or 0) then x = forth[k + 1] or 0 else x = (forth[k - 1] or 0) + 1 end
			local x0 = x
			while x < n and x - k < m and a[a0 + x + 1] == b[b0 + x - k + 1] do x = x + 1 end
			forth[k] = x
			local other = back[delta - k]
			if is_odd and other and delta - k >= 1 - d and delta - k <= d - 1 and x + other >= n and x <= n and x - k <= m then return x0, x0 - k, x, x - k end
		end
		for k = -d, d, 2 do
			local x = 0
			if k == -d or k ~= d and (back[k - 1] or 0) < (back[k + 1] or 0) then x = back[k + 1] or 0 else x = (back[k - 1] or 0) + 1 end
			local x0 = x
			while x < n and x - k < m and a[a0 + n - x] == b[b0 + m - x + k] do x = x + 1 end
			back[k] = x
			local other = forth[delta - k]
			if not is_odd and other and delta - k >= -d and delta - k <= d and x + other >= n and x <= n and x - k <= m then return n - x, m - x + k, n - x0, m - x0 + k end
		end
	end
	return nil, nil, nil, nil
end
--: is_function(middle, { Ids, Ids, Span }, { Optional(Number), Optional(Number), Optional(Number), Optional(Number) })

-- The lines that occur once on both sides, as many as are in the same order there: pairs of indices.
local function anchors(a, b, span)
	--: is(a, Ids); is(b, Ids); is(span, Span)
	local count_a, count_b, place = {}, {}, {}
	--: is(count_a, Map(Number, Number)); is(count_b, Map(Number, Number)); is(place, Map(Number, Number))
	for i = span.a, span.a_end - 1 do local id = a[i] or 0 count_a[id] = (count_a[id] or 0) + 1 end
	for i = span.b, span.b_end - 1 do local id = b[i] or 0 count_b[id], place[id] = (count_b[id] or 0) + 1, i end
	-- The longest increasing run of places, by the smallest end for each length.
	--: Link = { a = Number, b = Number, before = Optional(Link) }
	local ends = {} --: is(ends, List(Link))
	for i = span.a, span.a_end - 1 do
		local id = a[i] or 0
		local at = count_a[id] == 1 and count_b[id] == 1 and place[id]
		if at then
			local low, high = 1, #ends + 1
			while low < high do
				local half = floor((low + high) / 2)
				local one = ends[half]
				if one and one.b < at then low = half + 1 else high = half end
			end
			ends[low] = { a = i, b = at, before = ends[low - 1] }
		end
	end
	local out, one = {}, ends[#ends] --: is(out, List(Link))
	while one do
		out[#out + 1] = one
		one = one.before
	end
	return out
end
--: is_function(anchors, { Ids, Ids, Span }, { List(Link) })

-- Takes one span off the stack and puts those on it that it splits into, the first one last. told(a, a_end, b, b_end): these differ.
local function split(a, b, stack, told)
	--: is(a, Ids); is(b, Ids); is(stack, List(Span)); is(told, Function({ Number, Number, Number, Number }, {}))
	local span = table.remove(stack)
	if not span then return 0 end
	local size = span.a_end - span.a + span.b_end - span.b
	while span.a < span.a_end and span.b < span.b_end and a[span.a] == b[span.b] do span.a, span.b = span.a + 1, span.b + 1 end
	while span.a < span.a_end and span.b < span.b_end and a[span.a_end - 1] == b[span.b_end - 1] do span.a_end, span.b_end = span.a_end - 1, span.b_end - 1 end
	if span.a == span.a_end and span.b == span.b_end then return size end
	if span.a == span.a_end or span.b == span.b_end then
		told(span.a, span.a_end, span.b, span.b_end)
		return size
	end
	local links = span.depth < DEEPEST and anchors(a, b, span) or {}
	if #links > 0 then
		-- They come from the last to the first.
		local a_end, b_end, depth = span.a_end, span.b_end, span.depth + 1
		for _, one in ipairs(links) do
			stack[#stack + 1] = { a = one.a, a_end = a_end, b = one.b, b_end = b_end, depth = depth }
			a_end, b_end = one.a, one.b
		end
		stack[#stack + 1] = { a = span.a, a_end = a_end, b = span.b, b_end = b_end, depth = depth }
		return size * 2
	end
	local x, y, x_end, y_end = middle(a, b, span)
	if not x or not y or not x_end or not y_end then told(span.a, span.a_end, span.b, span.b_end) return size + MOST * MOST / 16 end
	stack[#stack + 1] = { a = span.a + x_end, a_end = span.a_end, b = span.b + y_end, b_end = span.b_end, depth = DEEPEST }
	stack[#stack + 1] = { a = span.a, a_end = span.a + x, b = span.b, b_end = span.b + y, depth = DEEPEST }
	return size * 2
end
--: is_function(split, { Ids, Ids, List(Span), Function({ Number, Number, Number, Number }, {}) }, { Number })

-- Lines ----------------------------------------------------------------------------------------

local function key_of(line, how)
	--: is(line, String); is(how, How)
	if not how.ignores_space then return line end
	return (line:gsub("%s+", ""))
end
--: is_function(key_of, { String, How }, { String })

local function side_of(content, from, finish)
	--: is(content, pieces.Pieces); is(from, Number); is(finish, Number)
	return { content = content, at = from, finish = finish, rest = "", ids = {}, starts = { from } }
end
--: is_function(side_of, { pieces.Pieces, Number, Number }, { Side })

-- Reads some more lines; how many, 0 at the end.
local function read(side, known, how)
	--: is(side, Side); is(known, Known); is(how, How)
	if side.at >= side.finish then return 0 end
	local upto = min(side.finish, side.at + WINDOW)
	local text, base = side.rest .. pieces.between(side.content, side.at, upto), side.at - #side.rest
	local from, count = 1, 0
	local ids, starts = side.ids, side.starts
	local function add(last)
		--: is(last, Number)
		local key = key_of(text:sub(from, last), how)
		local id = known.ids[key]
		if not id then
			id = known.count + 1
			known.count, known.ids[key] = id, id
		end
		ids[#ids + 1], starts[#starts + 1], from, count = id, base + last, last + 1, count + 1
	end
	local last = text:find("\n", from, true)
	while last do
		add(last)
		last = text:find("\n", from, true)
	end
	if upto == side.finish and from <= #text then add(#text) end
	side.at, side.rest = upto, text:sub(from)
	-- A long line counts for as many as it could be.
	return count + floor((upto - base) / 64) + 1
end
--: is_function(read, { Side, Known, How }, { Number })

local Work = {}
Work.__index = Work

local function work_on(before, after, how)
	--: is(before, Side); is(after, Side); is(how, How)
	local known, stack, regions = { count = 0, ids = {} }, nil, {}
	--: is(known, Known); is(stack, Optional(List(Span))); is(regions, List(Region))
	return setmetatable({ before = before, after = after, how = how, known = known, stack = stack, regions = regions }, Work)
end

function M.new(before, after, how)
	--: is(before, pieces.Pieces); is(after, pieces.Pieces); is(how, How)
	return work_on(side_of(before, 0, before.bytes), side_of(after, 0, after.bytes), how)
end

function Work:step(lines)
	--: is(lines, Number)
	local done, before, after = 0, self.before, self.after
	while done < lines do
		local stack = self.stack
		if not stack then
			local count = read(before, self.known, self.how)
			if count == 0 then count = read(after, self.known, self.how) end
			if count == 0 then
				self.known = { count = 0, ids = {} }
				local all = { a = 1, a_end = #before.ids + 1, b = 1, b_end = #after.ids + 1, depth = 0 } --: is(all, Span)
				local stack_of = { all } --: is(stack_of, List(Span))
				self.stack = stack_of
			end
			done = done + count
		elseif #stack == 0 then return true
		else
			local regions = self.regions
			done = done + 1 + split(before.ids, after.ids, stack, function(a, a_end, b, b_end)
				local last = regions[#regions]
				local from_before, from_after = before.starts[a] or 0, after.starts[b] or 0
				local to_before, to_after = before.starts[a_end] or 0, after.starts[b_end] or 0
				if last and last.to_before == from_before and last.to_after == from_after then last.to_before, last.to_after = to_before, to_after
				else
					local new = { from_before = from_before, to_before = to_before, from_after = from_after, to_after = to_after } --: is(new, Region)
					regions[#regions + 1] = new
				end
			end)
		end
	end
	local stack = self.stack
	return stack ~= nil and #stack == 0
end
--: is_function(Work.step, { Work, Number }, { Boolean })

-- The start of the line with the byte before `at`, and the end of the line with `at`.
local function around(content, at)
	--: is(content, pieces.Pieces); is(at, Number)
	local from = at
	local first = at > 0 and at - 1 or 0
	local function start_of(place)
		--: is(place, Number)
		while place > 0 do
			local window = pieces.between(content, max(0, place - 4096), place)
			local last = window:match("^.*()\n")
			if last then return place - #window + last end
			place = place - #window
		end
		return 0
	end
	from = start_of(first)
	local to = at
	while to < content.bytes do
		local window = pieces.between(content, to, to + 4096)
		local found = window:find("\n", 1, true)
		if found then return from, to + found end
		to = to + #window
	end
	return from, content.bytes
end
--: is_function(around, { pieces.Pieces, Number }, { Number, Number })

function M.replaced(regions, before, after, from, to, length, how, most)
	--: is(most, Optional(Number)); is(regions, List(Region)); is(before, pieces.Pieces); is(after, pieces.Pieces); is(from, Number); is(to, Number); is(length, Number); is(how, How)
	local by = length - (to - from)
	-- What is compared again, in `after` as it is now: the lines with the edit, the line before, and each region that touches them.
	local first = around(after, from)
	local _, last = around(after, from + length)
	local head, tail, inner = {}, {}, {}
	--: is(head, List(Region)); is(tail, List(Region)); is(inner, List(Region))
	for _, one in ipairs(regions) do
		if one.to_after < first then head[#head + 1] = one
		elseif one.from_after > last - by then
			tail[#tail + 1] = { from_before = one.from_before, to_before = one.to_before, from_after = one.from_after + by, to_after = one.to_after + by }
		else inner[#inner + 1] = one end
	end
	local left, right = head[#head], tail[1]
	local touched, finish = inner[1], inner[#inner]
	-- Between two regions, a byte of one text is as far from the region before it as that of the other text.
	local from_after, from_before = first, first - (left and left.to_after - left.to_before or 0)
	if touched and touched.from_after < first then from_after, from_before = touched.from_after, touched.from_before end
	local to_after = last
	if finish and finish.to_after + by > last then to_after = finish.to_after + by end
	local to_before = right and right.from_before - (right.from_after - to_after) or before.bytes - (after.bytes - to_after)
	local is_whole = most ~= nil and to_before - from_before + to_after - from_after > most
	if is_whole then head[#head + 1] = { from_before = from_before, to_before = to_before, from_after = from_after, to_after = to_after }
	else
		local work = work_on(side_of(before, from_before, to_before), side_of(after, from_after, to_after), how)
		while not work:step(1e9) do end
		for _, one in ipairs(work.regions) do head[#head + 1] = one end
	end
	for _, one in ipairs(tail) do head[#head + 1] = one end
	return head, is_whole
end
--: is_function(M.replaced, { List(Region), pieces.Pieces, pieces.Pieces, Number, Number, Number, How, Optional(Number) }, { List(Region), Boolean })

-- Words ----------------------------------------------------------------------------------------

-- Words, runs of whitespace, and single letters of everything else.
local function words_of(text, known)
	--: is(text, String); is(known, Known)
	local ids, starts, at = {}, { 0 }, 1 --: is(ids, Ids); is(starts, List(Number))
	while at <= #text do
		local word = text:match("^[%w_\195-\223\128-\191]+", at) or text:match("^[ \t]+", at) or text:match("^[%z\1-\127\194-\244][\128-\191]*", at) or text:sub(at, at)
		local id = known.ids[word]
		if not id then
			id = known.count + 1
			known.count, known.ids[word] = id, id
		end
		at = at + #word
		ids[#ids + 1], starts[#starts + 1] = id, at - 1
	end
	return ids, starts
end
--: is_function(words_of, { String, Known }, { Ids, List(Number) })

function M.words(before, after)
	--: is(before, String); is(after, String)
	if before == "" or after == "" or #before + #after > M.MOST_WORDS then return nil, nil end
	local known = { count = 0, ids = {} } --: is(known, Known)
	local a, starts_a = words_of(before, known)
	local b, starts_b = words_of(after, known)
	local removed, added, stack, differs = {}, {}, { { a = 1, a_end = #a + 1, b = 1, b_end = #b + 1, depth = 0 } }, 0
	--: is(removed, List(Range)); is(added, List(Range)); is(stack, List(Span))
	local function put(list, from, to)
		--: is(list, List(Range)); is(from, Number); is(to, Number)
		if from >= to then return end
		local last = list[#list]
		if last and last.to_byte == from then last.to_byte = to else list[#list + 1] = { from_byte = from, to_byte = to } end
	end
	while #stack > 0 do
		split(a, b, stack, function(from_a, to_a, from_b, to_b)
			local a0, a1, b0, b1 = starts_a[from_a] or 0, starts_a[to_a] or 0, starts_b[from_b] or 0, starts_b[to_b] or 0
			put(removed, a0, a1) put(added, b0, b1)
			differs = differs + max(a1 - a0, b1 - b0)
		end)
	end
	if 1 - differs / max(#before, #after) < LEAST_SAME then return nil, nil end
	return removed, added
end
--: is_function(M.words, { String, String }, { Optional(List(Range)), Optional(List(Range)) })

return M
