-- Text segmentation by UAX #29 (for the version in segment_data): extended
-- grapheme cluster boundaries and default word boundaries.
--
-- segment.grapheme_breaks(cps) -> out
-- segment.word_breaks(cps) -> out
--   For code points cps, out[i] is true when there is a boundary between
--   cps[i] and cps[i + 1] and false otherwise; the last one is true and the
--   boundary at the start of the text is implied (as in linebreak.breaks).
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

-- The value of code points without any property.
local OTHER = 0

local function lookup(cp)
	local lo, hi = 1, nranges
	while lo < hi do
		local mid = floor((lo + hi + 1) / 2)
		local start = starts[mid]
		if start and start <= cp then lo = mid else hi = mid - 1 end
	end
	return values[lo] or OTHER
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
	--: is(cp, Number)
	--: returns(Boolean)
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

function M.grapheme_breaks(cps)
	--: is(cps, List(Number))
	--: returns(List(Boolean))
	local out = {}
	-- State after the code points so far: the number of Regional_Indicators
	-- ending there (GB12, GB13); whether they end with
	-- Extended_Pictographic Extend* (emoji) or with that and a ZWJ
	-- (emoji_zwj, GB11); whether they end with InCB=Linker InCB=Extend*
	-- (linker, GB9c).
	local ri, emoji, emoji_zwj, linker = 0, false, false, false
	local prev = nil
	for i, cp in ipairs(cps) do
		local v = value(cp)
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
	if cps[1] then out[#cps] = true end
	return out
end

local W_CR, W_LF, W_ZWJ, W_RI = W.CR, W.LF, W.ZWJ, W.Regional_Indicator
local W_KATAKANA, W_HL, W_SQ, W_DQ, W_NUMERIC, W_ENL, W_WSEG = W.Katakana, W.Hebrew_Letter, W.Single_Quote,
	W.Double_Quote, W.Numeric, W.ExtendNumLet, W.WSegSpace

local function set(...)
	local s = {}
	for _, name in ipairs({ ... }) do s[assert(W[name], name)] = true end
	return s
end

local NEWLINE = set("CR", "LF", "Newline")
local IGNORED = set("Extend", "Format", "ZWJ")
local AHLETTER = set("ALetter", "Hebrew_Letter")
local MIDLETTER_Q = set("MidLetter", "MidNumLet", "Single_Quote")
local MIDNUM_Q = set("MidNum", "MidNumLet", "Single_Quote")
local BEFORE_ENL = set("ALetter", "Hebrew_Letter", "Numeric", "Katakana", "ExtendNumLet")
local AFTER_ENL = set("ALetter", "Hebrew_Letter", "Numeric", "Katakana")

-- The first Word_Break after w[k] that WB4 doesn't attach to the one before
-- it, or nil.
local function next_character(w, k)
	k = k + 1
	local c = w[k]
	while c and IGNORED[c] do
		k = k + 1
		c = w[k]
	end
	return c
end

function M.word_breaks(cps)
	--: is(cps, List(Number))
	--: returns(List(Boolean))
	-- w[k], pict[k]: Word_Break and Extended_Pictographic of cps[k].
	local w, pict = {}, {}
	for k, cp in ipairs(cps) do
		local v = value(cp)
		w[k], pict[k] = floor(v / 16) % 32, floor(v / 2048) % 2 == 1
	end
	local out = {}
	-- The Word_Break of the character that cps[i] belongs to after WB4 and of
	-- the one before it, and whether an odd number of Regional_Indicators ends
	-- there.
	local A, AA, odd_ri = nil, nil, false
	for i, a in ipairs(w) do
		if not (A and IGNORED[a] and not NEWLINE[A]) then
			A, AA, odd_ri = a, A, a == W_RI and not odd_ri
		end
		local b = w[i + 1]
		local brk
		if not b then
			brk = true
		elseif a == W_CR and b == W_LF then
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
			local BB = (MIDLETTER_Q[b] or MIDNUM_Q[b] or b == W_DQ) and next_character(w, i + 1) or nil
			if AHLETTER[A] and AHLETTER[b] then
				brk = false
			elseif AHLETTER[A] and MIDLETTER_Q[b] and BB and AHLETTER[BB] then
				brk = false
			elseif AA and AHLETTER[AA] and MIDLETTER_Q[A] and AHLETTER[b] then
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
			elseif A == W_RI and b == W_RI and odd_ri then
				brk = false
			else
				brk = true
			end
		end
		out[i] = brk
	end
	return out
end

return M
