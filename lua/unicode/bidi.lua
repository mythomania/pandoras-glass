-- The Unicode Bidirectional Algorithm (UAX #9, for the version in
-- bidi_data): paragraph level (P2, P3), explicit levels and directions
-- (X1-X10), weak types (W1-W7), paired brackets (N0), neutral types
-- (N1, N2), implicit levels (I1, I2), and per line the reset of trailing
-- whitespace (L1) and reordering (L2). Mirroring (L4) is left to the
-- shaper, which mirrors in right-to-left runs.
--
-- bidi.paragraph(cps, base) -> para
--   cps are the code points of one paragraph (a B character, such as
--   U+2029, may only come last: the caller splits paragraphs). base is
--   "ltr", "rtl" or nil for the first strong character's direction (P2,
--   P3). para.level is the paragraph level (0 or 1). Characters that rule X9 removes
--   (Bidi_Class BN and the embedding and override controls LRE, RLE, LRO,
--   RLO, PDF) take the level of the character before them, or the
--   paragraph level at the start, so every code point has a level and a
--   removed character sits with its neighbor in visual order.
-- bidi.resolve(classes, base, cps) -> para
--   The same from Bidi_Class numbers (bidi.classes) instead of code points;
--   cps, optional, enables bracket pairs (N0).
-- bidi.stretches(para, count) -> { { first, last, level }, ... }
--   The count code points of the paragraph as maximal runs of one level before L1, in logical order.
-- bidi.line_levels(para, first, last) -> levels
--   levels[i] for i in first..last (indices into cps): the levels of the
--   line holding cps[first..last] after rule L1.
-- bidi.runs(para, first, last) -> { { first, last, level }, ... }
--   That line as maximal runs of one level after L1, in visual order left
--   to right (L2). Each run's code points are in logical order inside it;
--   an odd level is a right-to-left run.
-- bidi.visual_order(para, first, last) -> { i, ... }
--   The indices first..last in visual order left to right.
-- bidi.class(cp) -> Bidi_Class number; bidi.classes maps names to numbers.
local data = require("unicode.bidi_data")
local brackets = require("unicode.brackets_data")

-- levels: before L1. uniform: every level is that of the paragraph, and the lists are empty.
--: Para = { level = Number, levels = List(Number), classes = List(Number), uniform = Boolean }

-- An entry of the stack of X1-X8. after_pdi, after_pdf: the entry that a PDI
-- or a PDF goes back to, or nil where it has nothing to end.
--: Embedding = { level = Number, override = Optional(Number), after_pdi = Optional(Embedding), after_pdf = Optional(Embedding) }

-- A level run (BD7) of the characters that X9 keeps: their indices and their
-- types after X1-X8, and the levels of the runs around it. If it ends with an
-- isolate initiator, pdi is the index of the matching PDI, if there is one.
--: Run = { first = Number, level = Number, before = Number, after = Number, at = List(Number), types = List(Number), ends_in_initiator = Boolean, pdi = Optional(Number) }

-- An open bracket: the closing one it needs, its position in the sequence and
-- its depth from 1.
--: Open = { close = Number, at = Number, depth = Number, outer = Optional(Open) }

local M = {}

local floor = math.floor
local starts, values = data.starts, data.values
local nranges = #starts

local C = {}
for i, name in ipairs(data.classes) do C[name] = i end
M.classes = C

local L, R, AL, EN, AN, ON = assert(C.L), assert(C.R), assert(C.AL), assert(C.EN), assert(C.AN), assert(C.ON)
local ES, ET, CS, NSM, BN, B, S = C.ES, C.ET, C.CS, C.NSM, C.BN, C.B, C.S
local LRE, LRO, RLE, RLO, PDF, LRI, RLI, FSI, PDI = C.LRE, C.LRO, C.RLE, C.RLO, C.PDF, C.LRI, C.RLI, C.FSI, C.PDI

-- BD2: the deepest explicit embedding level.
local MAX_DEPTH = 125
-- BD16: the size of the bracket stack.
local MAX_BRACKETS = 63

local function set(...)
	local s = {}
	for _, name in ipairs({ ... }) do s[assert(C[name], name)] = true end
	return s
end

local REMOVED = set("BN", "LRE", "LRO", "RLE", "RLO", "PDF")
local ISOLATE = set("LRI", "RLI", "FSI")
-- NI of the N rules.
local NEUTRAL = set("B", "S", "WS", "ON", "LRI", "RLI", "FSI", "PDI")
-- L1: characters reset to the paragraph level when they end a line or
-- come before a segment or paragraph separator.
local TRAILING = set("WS", "LRI", "RLI", "FSI", "PDI", "BN", "LRE", "LRO", "RLE", "RLO", "PDF")
-- Classes that can make a level other than the paragraph level when the
-- paragraph level is 0.
local NOT_LTR = set("R", "AL", "AN", "LRE", "LRO", "RLE", "RLO", "LRI", "RLI", "FSI")

local function lookup(cp)
	local lo, hi = 1, nranges
	while lo < hi do
		local mid = floor((lo + hi + 1) / 2)
		local start = starts[mid]
		if start and start <= cp then lo = mid else hi = mid - 1 end
	end
	return values[lo] or L
end

-- Memo of looked-up classes; filled up front for Latin-1.
local cache = {}
for cp = 0, 255 do cache[cp] = lookup(cp) end

function M.class(cp)
	--: is(cp, Number)
	--: returns(Number)
	local c = cache[cp]
	if not c then
		c = lookup(cp)
		cache[cp] = c
	end
	return c
end

-- For each isolate initiator in cls its matching PDI (BD9).
local function match_isolates(cls)
	local match, open = {}, {}
	for i, c in ipairs(cls) do
		if ISOLATE[c] then
			open[#open + 1] = i
		elseif c == PDI then
			local initiator = table.remove(open)
			if initiator then match[initiator] = i end
		end
	end
	return match
end

-- P2, P3: the level given by the first strong character outside isolates in
-- cls from index `from` to before `stop` (nil: to the end), or nil when there
-- is none.
local function first_strong(cls, match, from, stop)
	local i = from
	local c = cls[i]
	while c and i ~= stop do
		if c == L then
			return 0
		elseif c == R or c == AL then
			return 1
		elseif ISOLATE[c] then
			local pdi = match[i]
			if not pdi then return nil end
			i = pdi
		end
		i = i + 1
		c = cls[i]
	end
	return nil
end

-- The next deeper level in a direction.
local function deeper(level, is_rtl)
	return (level % 2 == 1) == is_rtl and level + 2 or level + 1
end

-- X1-X10: the explicit levels into levels[], and the level runs.
local function level_runs(cls, match, para_level, levels)
	local top = { level = para_level, override = nil, after_pdi = nil, after_pdf = nil }
	--: is(top, Embedding)
	local overflow_isolate, overflow_embedding = 0, 0
	local runs, run = {}, nil
	--: is(run, Optional(Run))
	for i, c in ipairs(cls) do
		-- The entry that decides the level and type of this character.
		local own = top
		if c == RLE or c == LRE or c == RLO or c == LRO then
			local level = deeper(top.level, c == RLE or c == RLO)
			if level <= MAX_DEPTH and overflow_isolate == 0 and overflow_embedding == 0 then
				top = { level = level, override = c == RLO and R or c == LRO and L or nil, after_pdi = top.after_pdi,
					after_pdf = top }
			elseif overflow_isolate == 0 then
				overflow_embedding = overflow_embedding + 1
			end
		elseif ISOLATE[c] then
			local is_rtl = c == RLI or c == FSI and first_strong(cls, match, i + 1, match[i]) == 1
			local level = deeper(top.level, is_rtl)
			if level <= MAX_DEPTH and overflow_isolate == 0 and overflow_embedding == 0 then
				top = { level = level, override = nil, after_pdi = top, after_pdf = nil }
			else
				overflow_isolate = overflow_isolate + 1
			end
		elseif c == PDI then
			if overflow_isolate > 0 then
				overflow_isolate = overflow_isolate - 1
			elseif top.after_pdi then
				overflow_embedding = 0
				top = top.after_pdi
			end
			own = top
		elseif c == PDF then
			if overflow_isolate > 0 then
				-- X7: nothing.
			elseif overflow_embedding > 0 then
				overflow_embedding = overflow_embedding - 1
			elseif top.after_pdf then
				top = top.after_pdf
			end
		end
		local level = c == B and para_level or own.level
		levels[i] = level
		if not REMOVED[c] then
			if not run or run.level ~= level then
				local before = run and run.level or para_level
				if run then run.after = level end
				local new = { first = i, level = level, before = before, after = para_level, at = {}, types = {},
					ends_in_initiator = false, pdi = nil }
				--: is(new, Run)
				local place = #runs + 1
				runs[place] = new
				run = runs[place]
			end
			run.at[#run.at + 1] = i
			run.types[#run.types + 1] = c ~= B and own.override or c
			run.ends_in_initiator = ISOLATE[c] == true
			run.pdi = match[i]
		end
	end
	return runs
end

-- The direction a resolved type counts as in N0-N2: L, R (for R, EN, AN)
-- or nil.
local function strong(c)
	if c == L then return L end
	if c == R or c == EN or c == AN then return R end
	return nil
end

-- Sets ty[k] = x for the bracket at k and the characters after it whose
-- type before W1 was NSM (N0).
local function set_bracket(ty, before_w1, k, x)
	repeat
		ty[k] = x
		k = k + 1
	until before_w1[k] ~= NSM
end

-- The bracket pairs (BD16) in order of their opening brackets.
local function bracket_pairs(ty, at, cps)
	local found = {}
	local top = nil
	--: is(top, Optional(Open))
	for k, i in ipairs(at) do
		local cp = ty[k] == ON and cps[i]
		local close = cp and brackets.opening[cp]
		local closed = cp and brackets.closing[cp]
		if close then
			local depth = top and top.depth + 1 or 1
			if depth > MAX_BRACKETS then break end
			top = { close = close, at = k, depth = depth, outer = top }
		elseif closed then
			local open = top
			while open and open.close ~= closed do open = open.outer end
			if open then
				found[#found + 1] = { open = open.at, close = k }
				top = open.outer
			end
		end
	end
	table.sort(found, function(a, b) return a.open < b.open end)
	return found
end

-- N0 over a sequence with types ty[], embedding direction e.
local function brackets_n0(ty, before_w1, at, cps, e, sos)
	local opp = e == L and R or L
	for _, pair in ipairs(bracket_pairs(ty, at, cps)) do
		local found_e, found_opp = false, false
		for k = pair.open + 1, pair.close - 1 do
			local d = strong(ty[k])
			if d == e then
				found_e = true
				break
			elseif d then
				found_opp = true
			end
		end
		local x = nil
		if found_e then
			x = e
		elseif found_opp then
			local before = sos
			for k = pair.open - 1, 1, -1 do
				local d = strong(ty[k])
				if d then
					before = d
					break
				end
			end
			x = before == opp and opp or e
		end
		if x then
			set_bracket(ty, before_w1, pair.open, x)
			set_bracket(ty, before_w1, pair.close, x)
		end
	end
end

local function fill(ty, from, to, x)
	for k = from, to do ty[k] = x end
end

-- W1-W7, N0-N2 and I1-I2 over one isolating run sequence: the characters at
-- the indices at[] of the paragraph with the types types[] after X1-X8, at
-- embedding level lvl. Sets their levels.
local function resolve_sequence(levels, lvl, at, types, sos, eos, cps)
	local ty = {}
	local e = lvl % 2 == 0 and L or R
	-- W1-W3
	local previous, last = sos, sos
	for k, c in ipairs(types) do
		if c == NSM then c = (ISOLATE[previous] or previous == PDI) and ON or previous end
		previous = c
		if c == L or c == R or c == AL then
			last = c
			if c == AL then c = R end
		elseif c == EN and last == AL then
			c = AN
		end
		ty[k] = c
	end
	-- W4, and W5 for what comes after EN
	for k, c in ipairs(ty) do
		local before, after = ty[k - 1], ty[k + 1]
		if c == ES and before == EN and after == EN then
			ty[k] = EN
		elseif c == CS and (before == EN or before == AN) and after == before then
			ty[k] = before
		end
	end
	for k, c in ipairs(ty) do
		if c == ET and ty[k - 1] == EN then ty[k] = EN end
	end
	-- W5 for what comes before EN
	for k = #ty - 1, 1, -1 do
		if ty[k] == ET and ty[k + 1] == EN then ty[k] = EN end
	end
	-- W6, W7
	last = sos
	for k, c in ipairs(ty) do
		if c == ES or c == ET or c == CS then
			ty[k] = ON
		elseif c == L or c == R then
			last = c
		elseif c == EN and last == L then
			ty[k] = L
		end
	end
	brackets_n0(ty, types, at, cps, e, sos)
	-- N1, N2: neutral is the first of the neutral characters before k.
	local before, neutral = sos, nil
	for k, c in ipairs(ty) do
		if NEUTRAL[c] then
			neutral = neutral or k
		else
			local d = c == L and L or R
			if neutral then fill(ty, neutral, k - 1, before == d and d or e) end
			before, neutral = d, nil
		end
	end
	if neutral then fill(ty, neutral, #ty, before == eos and eos or e) end
	-- I1, I2
	for k, i in ipairs(at) do
		local c = ty[k]
		if lvl % 2 == 0 then
			if c == R then
				levels[i] = lvl + 1
			elseif c == AN or c == EN then
				levels[i] = lvl + 2
			end
		elseif c == L or c == EN or c == AN then
			levels[i] = lvl + 1
		end
	end
end

-- X10: resolves the isolating run sequences.
local function sequences(runs, levels, para_level, cps)
	--: is(runs, List(Run))
	--: returns()
	local run_at, is_continuation = {}, {}
	for _, run in ipairs(runs) do run_at[run.first] = run end
	for _, run in ipairs(runs) do
		if not is_continuation[run] then
			local at, types, last = run.at, run.types, run
			-- BD13: the run that begins with the matching PDI.
			local following = run.pdi and run_at[run.pdi]
			while following do
				for _, i in ipairs(following.at) do at[#at + 1] = i end
				for _, c in ipairs(following.types) do types[#types + 1] = c end
				is_continuation[following] = true
				last = following
				following = following.pdi and run_at[following.pdi]
			end
			local after = last.ends_in_initiator and para_level or last.after
			local sos = math.max(run.level, run.before) % 2 == 0 and L or R
			local eos = math.max(run.level, after) % 2 == 0 and L or R
			resolve_sequence(levels, run.level, at, types, sos, eos, cps)
		end
	end
end

-- Without right-to-left, Arabic number and explicit classes every character of a left-to-right paragraph resolves to L at
-- level 0.
local LEFT_TO_RIGHT = { level = 0, levels = {}, classes = {}, uniform = true }
--: is(LEFT_TO_RIGHT, Para)

function M.resolve(cls, base, cps)
	--: is(cls, List(Number))
	--: is(base, Optional(String))
	--: is(cps, Optional(List(Number)))
	--: returns(Para)
	local is_ltr = base ~= "rtl"
	for _, c in ipairs(cls) do
		if NOT_LTR[c] then is_ltr = false end
		if not is_ltr then break end
	end
	if is_ltr then return LEFT_TO_RIGHT end
	local match = match_isolates(cls)
	local para_level = base == "rtl" and 1 or base ~= "ltr" and first_strong(cls, match, 1, nil) or 0
	local levels = {}
	sequences(level_runs(cls, match, para_level, levels), levels, para_level, cps or {})
	for i, c in ipairs(cls) do
		if REMOVED[c] then levels[i] = levels[i - 1] or para_level end
	end
	local para = { level = para_level, levels = levels, classes = cls, uniform = false }
	--: is(para, Para)
	return para
end

function M.paragraph(cps, base)
	--: is(cps, List(Number))
	--: returns(Para)
	local is_ltr = base ~= "rtl"
	for _, cp in ipairs(cps) do
		if NOT_LTR[M.class(cp)] then is_ltr = false end
		if not is_ltr then break end
	end
	if is_ltr then return LEFT_TO_RIGHT end
	local cls = {}
	for i, cp in ipairs(cps) do cls[i] = M.class(cp) end
	return M.resolve(cls, base, cps)
end

function M.get_level_runs(para, count)
	--: is(para, Para)
	if para.uniform then return count > 0 and { { first = 1, last = count, level = para.level } } or {} end
	local out, current = {}, nil
	for i, level in ipairs(para.levels) do
		if current and current.level == level then
			current.last = i
		else
			local place = #out + 1
			out[place] = { first = i, last = i, level = level }
			current = out[place]
		end
	end
	return out
end

local function reverse(list, from, to)
	while from < to do
		list[from], list[to] = list[to], list[from]
		from, to = from + 1, to - 1
	end
end

-- The runs of one level after L1, in logical order.
local function logical_runs(para, first, last)
	--: is(para, Para)
	if para.uniform and first <= last then return { { first = first, last = last, level = para.level } } end
	local runs, run = {}, nil
	local reset = true
	for i = last, first, -1 do
		local c, level = para.classes[i], para.levels[i]
		if not c or not level then error("bidi: no code point " .. i) end
		if c == S or c == B then
			reset = true
		elseif not TRAILING[c] then
			reset = false
		end
		if reset then level = para.level end
		if run and run.level == level then
			run.first = i
		else
			local place = #runs + 1
			runs[place] = { first = i, last = i, level = level }
			run = runs[place]
		end
	end
	reverse(runs, 1, #runs)
	return runs
end

function M.line_levels(para, first, last)
	local out = {}
	for _, run in ipairs(logical_runs(para, first, last)) do
		for i = run.first, run.last do out[i] = run.level end
	end
	return out
end

function M.get_visual_runs(para, first, last)
	local runs = logical_runs(para, first, last)
	local highest, lowest_odd = 0, math.huge
	for _, run in ipairs(runs) do
		highest = math.max(highest, run.level)
		if run.level % 2 == 1 then lowest_odd = math.min(lowest_odd, run.level) end
	end
	-- L2: from the highest level down to the lowest odd level, reverse
	-- every maximal sequence of runs at that level or higher.
	for level = highest, lowest_odd, -1 do
		local from = nil
		for k, run in ipairs(runs) do
			if run.level >= level then
				from = from or k
			elseif from then
				reverse(runs, from, k - 1)
				from = nil
			end
		end
		if from then reverse(runs, from, #runs) end
	end
	return runs
end

function M.visual_order(para, first, last)
	local out = {}
	for _, run in ipairs(M.get_visual_runs(para, first, last)) do
		if run.level % 2 == 1 then
			for i = run.last, run.first, -1 do out[#out + 1] = i end
		else
			for i = run.first, run.last do out[#out + 1] = i end
		end
	end
	return out
end

return M
