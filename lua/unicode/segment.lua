-- Text segmentation by UAX #29 (for the version in segment_data): extended
-- grapheme cluster boundaries and default word boundaries.
--
-- segment.grapheme_breaks(cps, n, out) -> out
-- segment.word_breaks(cps, n, out) -> out
--   For cps[1..n] (code points), out[i] is true when there is a boundary
--   between cps[i] and cps[i + 1] and false otherwise; out[n] is true and
--   the boundary at the start of the text is implied (as in
--   linebreak.breaks). out defaults to a new table.
-- segment.wordlike(cp) -> boolean
--   Whether cp has General_Category Letter (L*) or Number (N*): letters of
--   every script, ideographs, kana, digits and other numbers. A word
--   segment holding such a code point is a word for word-wise caret
--   movement and selection; other segments (spaces, punctuation, symbols)
--   are not.
local data = require("unicode.segment_data")

local M = {}

local floor = math.floor
local starts, values = data.starts, data.values
local nranges = #starts

local function names(list)
	local t = {}
	for i, name in ipairs(list) do t[name] = i - 1 end
	return t
end
local G, W, I = names(data.gcb), names(data.wb), names(data.incb)

local function lookup(cp)
	local lo, hi = 1, nranges
	while lo < hi do
		local mid = floor((lo + hi + 1) / 2)
		if starts[mid] <= cp then lo = mid else hi = mid - 1 end
	end
	return values[lo]
end

-- Memo of looked-up values; filled up front for Latin-1.
local cache = {}
for cp = 0, 255 do cache[cp] = lookup(cp) end

local function value(cp)
	local v = cache[cp]
	if not v then
		v = lookup(cp)
		cache[cp] = v
	end
	return v
end

function M.wordlike(cp)
	return value(cp) >= 4096
end

local G_CR, G_LF, G_CONTROL, G_EXTEND, G_ZWJ, G_RI, G_PREPEND, G_SPACING = G.CR, G.LF, G.Control, G.Extend, G.ZWJ,
	G.Regional_Indicator, G.Prepend, G.SpacingMark
local G_L, G_V, G_T, G_LV, G_LVT = G.L, G.V, G.T, G.LV, G.LVT
local LINKER, CONSONANT, INCB_EXTEND = I.Linker, I.Consonant, I.Extend

-- Whether there is a grapheme cluster boundary between a code point of
-- Grapheme_Cluster_Break a and one of b (rules GB3-GB9b; the rules with
-- more context are in grapheme_breaks).
local function grapheme_boundary(a, b)
	if a == G_CR and b == G_LF then return false end
	if a == G_CONTROL or a == G_CR or a == G_LF or b == G_CONTROL or b == G_CR or b == G_LF then return true end
	if a == G_L and (b == G_L or b == G_V or b == G_LV or b == G_LVT) then return false end
	if (a == G_LV or a == G_V) and (b == G_V or b == G_T) then return false end
	if (a == G_LVT or a == G_T) and b == G_T then return false end
	if b == G_EXTEND or b == G_ZWJ or b == G_SPACING or a == G_PREPEND then return false end
	return nil
end

function M.grapheme_breaks(cps, n, out)
	n = n or #cps
	out = out or {}
	if n == 0 then return out end
	-- State after the code points so far: the number of Regional_Indicators
	-- ending there (GB12, GB13); whether they end with
	-- Extended_Pictographic Extend* (emoji) or with that and a ZWJ
	-- (emoji_zwj, GB11); whether they end with InCB=Linker InCB=Extend*
	-- (linker, GB9c).
	local ri, emoji, emoji_zwj, linker = 0, false, false, false
	local prev
	for i = 1, n do
		local v = value(cps[i])
		local g = v % 16
		local incb = floor(v / 512) % 4
		local pict = floor(v / 2048) % 2 == 1
		if prev then
			local brk = grapheme_boundary(prev, g)
			if brk == nil then
				if linker and incb == CONSONANT then
					brk = false
				elseif emoji_zwj and pict then
					brk = false
				elseif prev == G_RI and g == G_RI and ri % 2 == 1 then
					brk = false
				else
					brk = true
				end
			end
			out[i - 1] = brk
		end
		ri = g == G_RI and ri + 1 or 0
		emoji_zwj = emoji and g == G_ZWJ
		emoji = pict or (emoji and g == G_EXTEND)
		if incb == LINKER then
			linker = true
		elseif incb ~= INCB_EXTEND then
			linker = false
		end
		prev = g
	end
	out[n] = true
	return out
end

local W_CR, W_LF, W_NEWLINE, W_EXTEND, W_ZWJ, W_FORMAT, W_RI = W.CR, W.LF, W.Newline, W.Extend, W.ZWJ, W.Format,
	W.Regional_Indicator
local W_KATAKANA, W_HL, W_ALETTER, W_SQ, W_DQ, W_MIDNUMLET, W_MIDLETTER, W_MIDNUM, W_NUMERIC, W_ENL, W_WSEG =
	W.Katakana, W.Hebrew_Letter, W.ALetter, W.Single_Quote, W.Double_Quote, W.MidNumLet, W.MidLetter, W.MidNum,
	W.Numeric, W.ExtendNumLet, W.WSegSpace

local function set(...)
	local s = {}
	for _, c in ipairs({ ... }) do s[c] = true end
	return s
end

local NEWLINE = set(W_CR, W_LF, W_NEWLINE)
local IGNORED = set(W_EXTEND, W_FORMAT, W_ZWJ)
local AHLETTER = set(W_ALETTER, W_HL)
local MIDLETTER_Q = set(W_MIDLETTER, W_MIDNUMLET, W_SQ)
local MIDNUM_Q = set(W_MIDNUM, W_MIDNUMLET, W_SQ)
local BEFORE_ENL = set(W_ALETTER, W_HL, W_NUMERIC, W_KATAKANA, W_ENL)
local AFTER_ENL = set(W_ALETTER, W_HL, W_NUMERIC, W_KATAKANA)

function M.word_breaks(cps, n, out)
	n = n or #cps
	out = out or {}
	if n == 0 then return out end
	-- w[k], pict[k]: Word_Break and Extended_Pictographic of cps[k]. After
	-- WB4, cps[k] belongs to the character cps[base[k]], whose Word_Break
	-- is eff[k]; ri[k] counts the Regional_Indicators of the sequence after
	-- WB4 that end there.
	local w, pict, base, eff, ri = {}, {}, {}, {}, {}
	for k = 1, n do
		local v = value(cps[k])
		local wk = floor(v / 16) % 32
		w[k], pict[k] = wk, floor(v / 2048) % 2 == 1
		if k > 1 and IGNORED[wk] and not NEWLINE[eff[k - 1]] then
			base[k], eff[k], ri[k] = base[k - 1], eff[k - 1], ri[k - 1]
		else
			base[k], eff[k] = k, wk
			ri[k] = wk == W_RI and (k > 1 and ri[k - 1] or 0) + 1 or 0
		end
	end
	-- after[k]: the Word_Break of the first code point after k that WB4
	-- doesn't attach to the one before it, or nil.
	local after = {}
	for k = n - 1, 1, -1 do
		local nx = w[k + 1]
		if IGNORED[nx] then after[k] = after[k + 1] else after[k] = nx end
	end
	for i = 1, n - 1 do
		local a, b = w[i], w[i + 1]
		local brk
		if a == W_CR and b == W_LF then
			brk = false
		elseif NEWLINE[a] or NEWLINE[b] then
			brk = true
		elseif a == W_ZWJ and pict[i + 1] then
			brk = false
		elseif a == W_WSEG and b == W_WSEG then
			brk = false
		elseif IGNORED[b] then
			brk = false
		else
			local A = eff[i]
			local AA = base[i] > 1 and eff[base[i] - 1] or nil
			local BB = after[i + 1]
			if AHLETTER[A] and AHLETTER[b] then
				brk = false
			elseif AHLETTER[A] and MIDLETTER_Q[b] and AHLETTER[BB] then
				brk = false
			elseif AHLETTER[AA] and MIDLETTER_Q[A] and AHLETTER[b] then
				brk = false
			elseif A == W_HL and b == W_SQ then
				brk = false
			elseif A == W_HL and b == W_DQ and BB == W_HL then
				brk = false
			elseif AA == W_HL and A == W_DQ and b == W_HL then
				brk = false
			elseif (A == W_NUMERIC or AHLETTER[A]) and b == W_NUMERIC then
				brk = false
			elseif A == W_NUMERIC and AHLETTER[b] then
				brk = false
			elseif AA == W_NUMERIC and MIDNUM_Q[A] and b == W_NUMERIC then
				brk = false
			elseif A == W_NUMERIC and MIDNUM_Q[b] and BB == W_NUMERIC then
				brk = false
			elseif A == W_KATAKANA and b == W_KATAKANA then
				brk = false
			elseif BEFORE_ENL[A] and b == W_ENL then
				brk = false
			elseif A == W_ENL and AFTER_ENL[b] then
				brk = false
			elseif A == W_RI and b == W_RI and ri[i] % 2 == 1 then
				brk = false
			else
				brk = true
			end
		end
		out[i] = brk
	end
	out[n] = true
	return out
end

return M
