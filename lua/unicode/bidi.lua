-- The Unicode Bidirectional Algorithm (UAX #9, for the version in
-- bidi_data): paragraph level (P2, P3), explicit levels and directions
-- (X1-X10), weak types (W1-W7), paired brackets (N0), neutral types
-- (N1, N2), implicit levels (I1, I2), and per line the reset of trailing
-- whitespace (L1) and reordering (L2). Mirroring (L4) is left to the
-- shaper, which mirrors in right-to-left runs.
--
-- bidi.paragraph(cps, n, base) -> para
--   cps[1..n] are the code points of one paragraph (a B character, such
--   as U+2029, may only come last: the caller splits paragraphs). base is
--   "ltr", "rtl" or nil for the first strong character's direction (P2,
--   P3). para.level is the paragraph level (0 or 1), para.levels[i] the
--   resolved level of cps[i] before L1. Characters that rule X9 removes
--   (Bidi_Class BN and the embedding and override controls LRE, RLE, LRO,
--   RLO, PDF) take the level of the character before them, or the
--   paragraph level at the start, so every code point has a level and a
--   removed character sits with its neighbor in visual order.
-- bidi.resolve(classes, n, base, cps) -> para
--   The same from Bidi_Class numbers (bidi.classes) instead of code points;
--   cps, optional, enables bracket pairs (N0).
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

local M = {}

local floor = math.floor
local starts, values = data.starts, data.values
local nranges = #starts

local C = {}
for i, name in ipairs(data.classes) do C[name] = i end
M.classes = C

local L, R, AL, EN, ES, ET, AN, CS, NSM, BN, B, S, WS, ON = C.L, C.R, C.AL, C.EN, C.ES, C.ET, C.AN, C.CS, C.NSM,
	C.BN, C.B, C.S, C.WS, C.ON
local LRE, LRO, RLE, RLO, PDF, LRI, RLI, FSI, PDI = C.LRE, C.LRO, C.RLE, C.RLO, C.PDF, C.LRI, C.RLI, C.FSI, C.PDI

-- BD2: the deepest explicit embedding level.
local MAX_DEPTH = 125
-- BD16: the size of the bracket stack.
local MAX_BRACKETS = 63

local function set(...)
	local s = {}
	for _, c in ipairs({ ... }) do s[c] = true end
	return s
end

local REMOVED = set(BN, LRE, LRO, RLE, RLO, PDF)
local ISOLATE = set(LRI, RLI, FSI)
-- NI of the N rules.
local NEUTRAL = set(B, S, WS, ON, LRI, RLI, FSI, PDI)
-- L1: characters reset to the paragraph level when they end a line or
-- come before a segment or paragraph separator.
local TRAILING = set(WS, LRI, RLI, FSI, PDI, BN, LRE, LRO, RLE, RLO, PDF)
-- Classes that can make a level other than the paragraph level when the
-- paragraph level is 0.
local NOT_LTR = set(R, AL, AN, LRE, LRO, RLE, RLO, LRI, RLI, FSI)

local function lookup(cp)
	local lo, hi = 1, nranges
	while lo < hi do
		local mid = floor((lo + hi + 1) / 2)
		if starts[mid] <= cp then lo = mid else hi = mid - 1 end
	end
	return values[lo]
end

-- Memo of looked-up classes; filled up front for Latin-1.
local cache = {}
for cp = 0, 255 do cache[cp] = lookup(cp) end

local function class(cp)
	local c = cache[cp]
	if not c then
		c = lookup(cp)
		cache[cp] = c
	end
	return c
end
M.class = class

-- For each isolate initiator in cls[1..n] its matching PDI (BD9), and for
-- each matched PDI its initiator.
local function match_isolates(cls, n)
	local match, stack, sp = {}, {}, 0
	for i = 1, n do
		local c = cls[i]
		if ISOLATE[c] then
			sp = sp + 1
			stack[sp] = i
		elseif c == PDI and sp > 0 then
			match[stack[sp]] = i
			match[i] = stack[sp]
			sp = sp - 1
		end
	end
	return match
end

-- P2, P3: the level given by the first strong character in cls[from..to]
-- outside isolates, or nil when there is none.
local function first_strong(cls, match, from, to)
	local i = from
	while i <= to do
		local c = cls[i]
		if c == L then
			return 0
		elseif c == R or c == AL then
			return 1
		elseif ISOLATE[c] then
			local j = match[i]
			if not j then return nil end
			i = j
		end
		i = i + 1
	end
	return nil
end

-- X1-X8: explicit levels into levels[], and the types after directional
-- overrides into t[].
local function explicit(cls, n, match, para_level, levels, t)
	local lvl, ovr, iso = { para_level }, { 0 }, { false }
	local sp = 1
	local overflow_isolate, overflow_embedding, valid_isolate = 0, 0, 0
	for i = 1, n do
		local c = cls[i]
		t[i] = c
		if c == RLE or c == LRE or c == RLO or c == LRO then
			local cur = lvl[sp]
			levels[i] = cur
			local new
			if c == RLE or c == RLO then
				new = cur % 2 == 0 and cur + 1 or cur + 2
			else
				new = cur % 2 == 0 and cur + 2 or cur + 1
			end
			if new <= MAX_DEPTH and overflow_isolate == 0 and overflow_embedding == 0 then
				sp = sp + 1
				lvl[sp] = new
				ovr[sp] = (c == RLO and R) or (c == LRO and L) or 0
				iso[sp] = false
			elseif overflow_isolate == 0 then
				overflow_embedding = overflow_embedding + 1
			end
		elseif c == RLI or c == LRI or c == FSI then
			local cur = lvl[sp]
			levels[i] = cur
			if ovr[sp] ~= 0 then t[i] = ovr[sp] end
			local rtl = c == RLI
			if c == FSI then
				rtl = first_strong(cls, match, i + 1, (match[i] or n + 1) - 1) == 1
			end
			local new
			if rtl then
				new = cur % 2 == 0 and cur + 1 or cur + 2
			else
				new = cur % 2 == 0 and cur + 2 or cur + 1
			end
			if new <= MAX_DEPTH and overflow_isolate == 0 and overflow_embedding == 0 then
				valid_isolate = valid_isolate + 1
				sp = sp + 1
				lvl[sp], ovr[sp], iso[sp] = new, 0, true
			else
				overflow_isolate = overflow_isolate + 1
			end
		elseif c == PDI then
			if overflow_isolate > 0 then
				overflow_isolate = overflow_isolate - 1
			elseif valid_isolate > 0 then
				overflow_embedding = 0
				while not iso[sp] do sp = sp - 1 end
				sp = sp - 1
				valid_isolate = valid_isolate - 1
			end
			levels[i] = lvl[sp]
			if ovr[sp] ~= 0 then t[i] = ovr[sp] end
		elseif c == PDF then
			levels[i] = lvl[sp]
			if overflow_isolate > 0 then
				-- X7: nothing.
			elseif overflow_embedding > 0 then
				overflow_embedding = overflow_embedding - 1
			elseif not iso[sp] and sp >= 2 then
				sp = sp - 1
			end
		elseif c == B then
			levels[i] = para_level
		else
			levels[i] = lvl[sp]
			if ovr[sp] ~= 0 and c ~= BN then t[i] = ovr[sp] end
		end
	end
end

-- The direction a resolved type counts as in N0-N2: L, R (for R, EN, AN)
-- or nil.
local function strong(c)
	if c == L then return L end
	if c == R or c == EN or c == AN then return R end
	return nil
end

-- Sets ty[k] = x for the bracket at k and the characters after it whose
-- type before W1 (pre[]) was NSM (N0).
local function set_bracket(ty, pre, s, m, k, x)
	ty[k] = x
	k = k + 1
	while k <= m and pre[s[k]] == NSM do
		ty[k] = x
		k = k + 1
	end
end

-- N0 over the sequence s[1..m] with types ty[], embedding direction e.
local function brackets_n0(ty, pre, s, m, cps, e, sos)
	local opening, closing = brackets.opening, brackets.closing
	local stack_close, stack_pos, sp = {}, {}, 0
	local pairs_open, pairs_close, np = {}, {}, 0
	for k = 1, m do
		if ty[k] == ON then
			local cp = cps[s[k]]
			local o = opening[cp]
			if o then
				if sp == MAX_BRACKETS then break end
				sp = sp + 1
				stack_close[sp], stack_pos[sp] = o, k
			else
				local c = closing[cp]
				if c then
					for d = sp, 1, -1 do
						if stack_close[d] == c then
							np = np + 1
							pairs_open[np], pairs_close[np] = stack_pos[d], k
							sp = d - 1
							break
						end
					end
				end
			end
		end
	end
	if np == 0 then return end
	-- Pairs in order of their opening brackets.
	local order = {}
	for p = 1, np do order[p] = p end
	table.sort(order, function(a, b) return pairs_open[a] < pairs_open[b] end)
	local opp = e == L and R or L
	for _, p in ipairs(order) do
		local o, c = pairs_open[p], pairs_close[p]
		local found_e, found_opp = false, false
		for k = o + 1, c - 1 do
			local d = strong(ty[k])
			if d == e then
				found_e = true
				break
			elseif d then
				found_opp = true
			end
		end
		local x
		if found_e then
			x = e
		elseif found_opp then
			local before = sos
			for k = o - 1, 1, -1 do
				local d = strong(ty[k])
				if d then
					before = d
					break
				end
			end
			x = before == opp and opp or e
		end
		if x then
			set_bracket(ty, pre, s, m, o, x)
			set_bracket(ty, pre, s, m, c, x)
		end
	end
end

-- W1-W7, N0-N2 and I1-I2 over one isolating run sequence s[1..m] (indices
-- into the paragraph) at embedding level lvl; t[] holds the types after
-- X1-X8. Sets levels[s[k]].
local function resolve_sequence(levels, lvl, t, s, m, sos, eos, cps)
	local ty = {}
	for k = 1, m do ty[k] = t[s[k]] end
	local e = lvl % 2 == 0 and L or R
	-- W1
	for k = 1, m do
		if ty[k] == NSM then
			if k == 1 then
				ty[k] = sos
			else
				local p = ty[k - 1]
				ty[k] = (p == LRI or p == RLI or p == FSI or p == PDI) and ON or p
			end
		end
	end
	-- W2, W3
	local last = sos
	for k = 1, m do
		local c = ty[k]
		if c == L or c == R or c == AL then
			last = c
			if c == AL then ty[k] = R end
		elseif c == EN and last == AL then
			ty[k] = AN
		end
	end
	-- W4
	for k = 2, m - 1 do
		local c = ty[k]
		if c == ES then
			if ty[k - 1] == EN and ty[k + 1] == EN then ty[k] = EN end
		elseif c == CS then
			local p = ty[k - 1]
			if (p == EN or p == AN) and ty[k + 1] == p then ty[k] = p end
		end
	end
	-- W5
	local k = 1
	while k <= m do
		if ty[k] == ET then
			local j = k
			while j < m and ty[j + 1] == ET do j = j + 1 end
			if (k > 1 and ty[k - 1] == EN) or (j < m and ty[j + 1] == EN) then
				for q = k, j do ty[q] = EN end
			end
			k = j + 1
		else
			k = k + 1
		end
	end
	-- W6, W7
	last = sos
	for q = 1, m do
		local c = ty[q]
		if c == ES or c == ET or c == CS then
			ty[q] = ON
		elseif c == L or c == R then
			last = c
		elseif c == EN and last == L then
			ty[q] = L
		end
	end
	if cps then brackets_n0(ty, t, s, m, cps, e, sos) end
	-- N1, N2
	k = 1
	while k <= m do
		if NEUTRAL[ty[k]] then
			local j = k
			while j < m and NEUTRAL[ty[j + 1]] do j = j + 1 end
			local before = k == 1 and sos or strong(ty[k - 1])
			local after = j == m and eos or strong(ty[j + 1])
			local x = before == after and before or e
			for q = k, j do ty[q] = x end
			k = j + 1
		else
			k = k + 1
		end
	end
	-- I1, I2
	for q = 1, m do
		local c = ty[q]
		local i = s[q]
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

-- X9, X10: the isolating run sequences of the characters that X9 keeps,
-- each resolved by resolve_sequence.
local function sequences(para, cls, t, n, match, cps)
	local levels, para_level = para.levels, para.level
	-- The embedding levels of X1-X8, while levels[] receives I1 and I2.
	local elev = {}
	for i = 1, n do elev[i] = levels[i] end
	local kept, nk, kept_pos = {}, 0, {}
	for i = 1, n do
		if not REMOVED[cls[i]] then
			nk = nk + 1
			kept[nk] = i
			kept_pos[i] = nk
		end
	end
	-- Level runs as ranges of kept[]: run r is kept[rs[r]..re[r]].
	local rs, re, nr = {}, {}, 0
	local run_at = {}
	for q = 1, nk do
		if q == 1 or elev[kept[q]] ~= elev[kept[q - 1]] then
			if nr > 0 then re[nr] = q - 1 end
			nr = nr + 1
			rs[nr] = q
			run_at[kept[q]] = nr
		end
	end
	if nr > 0 then re[nr] = nk end
	-- A run continues the sequence of the run ending with the initiator
	-- that its first character, a PDI, matches (BD13).
	local continues = {}
	for r = 1, nr do
		local last = kept[re[r]]
		local j = ISOLATE[cls[last]] and match[last]
		if j and run_at[j] then continues[run_at[j]] = true end
	end
	local s = {}
	for r = 1, nr do
		if not continues[r] then
			local m = 0
			local q = r
			while true do
				for p = rs[q], re[q] do
					m = m + 1
					s[m] = kept[p]
				end
				local last = kept[re[q]]
				local j = ISOLATE[cls[last]] and match[last]
				if not (j and run_at[j]) then break end
				q = run_at[j]
			end
			local lvl = elev[s[1]]
			local before = rs[r] > 1 and elev[kept[rs[r] - 1]] or para_level
			local last = s[m]
			local after = para_level
			local p = kept_pos[last] + 1
			if not ISOLATE[cls[last]] and p <= nk then after = elev[kept[p]] end
			local sos = math.max(lvl, before) % 2 == 0 and L or R
			local eos = math.max(lvl, after) % 2 == 0 and L or R
			resolve_sequence(levels, lvl, t, s, m, sos, eos, cps)
		end
	end
end

function M.resolve(cls, n, base, cps)
	n = n or #cls
	local match = match_isolates(cls, n)
	local para_level
	if base == "ltr" then
		para_level = 0
	elseif base == "rtl" then
		para_level = 1
	else
		para_level = first_strong(cls, match, 1, n) or 0
	end
	local levels = {}
	local para = { level = para_level, levels = levels, classes = cls, n = n, cps = cps }
	local ltr = para_level == 0
	if ltr then
		for i = 1, n do
			if NOT_LTR[cls[i]] then
				ltr = false
				break
			end
		end
	end
	if ltr then
		-- Without right-to-left, Arabic number and explicit classes every
		-- character of a left-to-right paragraph resolves to L at level 0.
		for i = 1, n do levels[i] = 0 end
		para.uniform = true
		return para
	end
	local t = {}
	explicit(cls, n, match, para_level, levels, t)
	sequences(para, cls, t, n, match, cps)
	for i = 1, n do
		if REMOVED[cls[i]] then levels[i] = i > 1 and levels[i - 1] or para_level end
	end
	return para
end

function M.paragraph(cps, n, base)
	n = n or #cps
	local cls = {}
	for i = 1, n do cls[i] = class(cps[i]) end
	return M.resolve(cls, n, base, cps)
end

function M.line_levels(para, first, last)
	local out = {}
	local levels, cls, pl = para.levels, para.classes, para.level
	local reset = true
	for i = last, first, -1 do
		local c = cls[i]
		if c == S or c == B then
			out[i] = pl
			reset = true
		elseif reset and TRAILING[c] then
			out[i] = pl
		else
			out[i] = levels[i]
			reset = false
		end
	end
	return out
end

function M.runs(para, first, last)
	if last < first then return {} end
	if para.uniform then return { { first = first, last = last, level = para.level } } end
	local lv = M.line_levels(para, first, last)
	local runs = {}
	local hi, lo_odd = 0, math.huge
	local i = first
	while i <= last do
		local j = i
		local l = lv[i]
		while j < last and lv[j + 1] == l do j = j + 1 end
		runs[#runs + 1] = { first = i, last = j, level = l }
		if l > hi then hi = l end
		if l % 2 == 1 and l < lo_odd then lo_odd = l end
		i = j + 1
	end
	-- L2: from the highest level down to the lowest odd level, reverse
	-- every maximal sequence of runs at that level or higher.
	local nr = #runs
	for level = hi, lo_odd, -1 do
		local a = 1
		while a <= nr do
			if runs[a].level >= level then
				local b = a
				while b < nr and runs[b + 1].level >= level do b = b + 1 end
				local x, y = a, b
				while x < y do
					runs[x], runs[y] = runs[y], runs[x]
					x, y = x + 1, y - 1
				end
				a = b + 1
			else
				a = a + 1
			end
		end
	end
	return runs
end

function M.visual_order(para, first, last)
	local out = {}
	for _, run in ipairs(M.runs(para, first, last)) do
		if run.level % 2 == 1 then
			for i = run.last, run.first, -1 do out[#out + 1] = i end
		else
			for i = run.first, run.last do out[#out + 1] = i end
		end
	end
	return out
end

return M
