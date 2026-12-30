-- Line break opportunities by the Unicode Line Breaking Algorithm (UAX #14,
-- the default rules of section 6 for the version in linebreak_data), with the
-- default class resolution of rule LB1.
local data = require("unicode.linebreak_data")

local M = {}

local floor = math.floor
local starts, values = data.starts, data.values
local nranges = #starts
local F = data.flags

-- Class numbers by name, as in data.classes.
local C = {}
for i, name in ipairs(data.classes) do C[name] = i end
M.classes = C
-- The class of code points without one, and those that LB1 and LB10 give.
local XX, AL, NS, CM = assert(C.XX), assert(C.AL), assert(C.NS), assert(C.CM)
local UNKNOWN = XX * 32

local DOTTED_CIRCLE = 0x25CC

-- Break values: after a code point, no break, a break opportunity, or a
-- mandatory break.
M.NONE, M.ALLOWED, M.MANDATORY = 0, 1, 2

-- The table value (class * 32 + flags) of code point cp.
local function lookup(cp)
	local lo, hi = 1, nranges
	while lo < hi do
		local mid = floor((lo + hi + 1) / 2)
		local start = starts[mid]
		if start and start <= cp then lo = mid else hi = mid - 1 end
	end
	return values[lo] or UNKNOWN
end

local ascii = {}
for cp = 0, 127 do ascii[cp] = lookup(cp) end

local function value(cp)
	return ascii[cp] or lookup(cp)
end

-- The Line_Break class number of cp, unresolved.
function M.class(cp)
	return floor(value(cp) / 32)
end

local function set(...)
	local s = {}
	for _, name in ipairs({ ... }) do s[assert(C[name], name)] = true end
	return s
end

local HARD = set("BK", "CR", "LF", "NL")
local NO_BASE = set("BK", "CR", "LF", "NL", "SP", "ZW")
local CLOSE_LB13 = set("CL", "CP", "EX", "SY")
local LB15A_BEFORE = set("BK", "CR", "LF", "NL", "OP", "QU", "GL", "SP", "ZW")
local LB15B_AFTER = set("SP", "GL", "WJ", "CL", "QU", "CP", "EX", "IS", "SY", "BK", "CR", "LF", "NL", "ZW")
local LB20A_BEFORE = set("BK", "CR", "LF", "NL", "SP", "ZW", "CB", "GL")
local NONSTART = set("BA", "HH", "HY", "NS")
local ALPHA = set("AL", "HL")
local IDEO = set("ID", "EB", "EM")
local AFFIX = set("PR", "PO")
local KOREAN = set("JL", "JV", "JT", "H2", "H3")
local ALNUM = set("AL", "HL", "NU")

-- The sequence of bases after rule LB9 (a code point with the combining marks and joiners that follow it) of the text at
-- hand: for base k, its class after LB1 and LB10 e[k], its flags fl[k], its code point cpk[k], the last one that belongs to
-- it cps[last[k]], and whether that is a ZWJ. Used again for the next text, as only M.breaks needs them.
local e, fl, cpk, last, ends_in_zwj = {}, {}, {}, {}, {}
-- A longer text leaves them empty, so that no large ones stay.
local MOST_KEPT = 4096

-- Whether there is a base k and it has the flag.
local function has(k, flag)
	local flags = fl[k]
	return flags ~= nil and floor(flags / flag) % 2 == 1
end
local function ea(k) return has(k, F.east_asian) end
local function pi(k) return has(k, F.pi) end
local function pf(k) return has(k, F.pf) end
local function aks(k) return e[k] == C.AK or e[k] == C.AS or cpk[k] == DOTTED_CIRCLE end

-- Break values after each code point of cps: out[i] is M.NONE, M.ALLOWED or
-- M.MANDATORY for the position between cps[i] and cps[i + 1], and the last
-- one is M.MANDATORY (rule LB3).
function M.breaks(cps)
	--: is(cps, List(Number))
	--: returns(List(Number))
	local BK, CR, LF, NL, SP, ZW, WJ, GL, ZWJ, SA, SG, AI, CJ, CB = C.BK, C.CR, C.LF, C.NL, C.SP, C.ZW, C.WJ, C.GL, C.ZWJ,
		C.SA, C.SG, C.AI, C.CJ, C.CB
	local HL, NU, EB, EM, OP, CL, CP, QU, IS, SY, BB = C.HL, C.NU, C.EB, C.EM, C.OP, C.CL, C.CP, C.QU, C.IS, C.SY, C.BB
	local B2, HY, HH, IN, PR, PO, JL, JV, JT, H2, H3, RI, AK, AP, AS, VI, VF = C.B2, C.HY, C.HH, C.IN, C.PR, C.PO, C.JL,
		C.JV, C.JT, C.H2, C.H3, C.RI, C.AK, C.AP, C.AS, C.VI, C.VF
	local out = {}
	local nb = 0
	local base_raw = nil
	for i, cp in ipairs(cps) do
		local v = value(cp)
		local cls, flags = floor(v / 32), v % 32
		if cls == AI or cls == SG or cls == XX then
			cls = AL
		elseif cls == SA then
			cls = (floor(flags / F.mark) % 2 == 1) and CM or AL
		elseif cls == CJ then
			cls = NS
		end
		local is_zwj = cls == ZWJ
		if (cls == CM or is_zwj) and base_raw and not NO_BASE[base_raw] then
			out[i - 1] = M.NONE
		else
			nb = nb + 1
			base_raw = cls
			if cls == CM or is_zwj then
				-- LB10: the properties of U+0041.
				cls, flags, cp = AL, 0, 0x41
			end
			e[nb], fl[nb], cpk[nb] = cls, flags, cp
		end
		last[nb], ends_in_zwj[nb] = i, is_zwj
	end
	-- What a longer text before this one left.
	for k = #e, nb + 1, -1 do e[k], fl[k], cpk[k], last[k], ends_in_zwj[k] = nil, nil, nil, nil, nil end
	-- Whether base k - 1 and base k - 2 end a sequence NU (SY | IS)*, and whether an odd number of RI bases ends at k - 1.
	local numseq, numseq_before, odd_ri = false, false, false
	-- The last base before k that is not SP, and its class.
	local j, J = 0, nil
	for k, B in ipairs(e) do
		local A, end_of_a = e[k - 1], last[k - 1]
		if A and end_of_a then
			if A ~= SP then j, J = k - 1, A end
			local before, before_j, after = e[k - 2], e[j - 1], e[k + 1]
			local r
			if A == BK then
				r = 2
			elseif A == CR and B == LF then
				r = 0
			elseif A == CR or A == LF or A == NL then
				r = 2
			elseif HARD[B] or B == SP or B == ZW then
				r = 0
			elseif J == ZW then
				r = 1
			elseif ends_in_zwj[k - 1] then
				r = 0
			elseif A == WJ or B == WJ then
				r = 0
			elseif A == GL then
				r = 0
			elseif B == GL and A ~= SP and A ~= HY and A ~= HH then
				r = 0
			elseif CLOSE_LB13[B] then
				r = 0
			elseif J == OP then
				r = 0
			elseif J == QU and pi(j) and (before_j == nil or LB15A_BEFORE[before_j]) then
				r = 0
			elseif B == QU and pf(k) and (after == nil or LB15B_AFTER[after]) then
				r = 0
			elseif A == SP and B == IS and after == NU then
				r = 1
			elseif B == IS then
				r = 0
			elseif (J == CL or J == CP) and B == NS then
				r = 0
			elseif J == B2 and B == B2 then
				r = 0
			elseif A == SP then
				r = 1
			elseif (B == QU and not pi(k)) or (A == QU and not pf(k - 1)) then
				r = 0
			elseif B == QU and not ea(k - 1) then
				r = 0
			elseif B == QU and not ea(k + 1) then
				r = 0
			elseif A == QU and not ea(k) then
				r = 0
			elseif A == QU and not ea(k - 2) then
				r = 0
			elseif A == CB or B == CB then
				r = 1
			elseif (A == HY or A == HH) and ALPHA[B] and (before == nil or LB20A_BEFORE[before]) then
				r = 0
			elseif NONSTART[B] or A == BB then
				r = 0
			elseif (A == HY or A == HH) and before == HL and B ~= HL then
				r = 0
			elseif A == SY and B == HL then
				r = 0
			elseif B == IN then
				r = 0
			elseif (ALPHA[A] and B == NU) or (A == NU and ALPHA[B]) then
				r = 0
			elseif (A == PR and IDEO[B]) or (IDEO[A] and B == PO) then
				r = 0
			elseif (AFFIX[A] and ALPHA[B]) or (ALPHA[A] and AFFIX[B]) then
				r = 0
			elseif AFFIX[B] and (((A == CL or A == CP) and numseq_before) or numseq) then
				r = 0
			elseif AFFIX[A] and B == OP and (after == NU or (after == IS and e[k + 2] == NU)) then
				r = 0
			elseif (AFFIX[A] or A == HY or A == IS) and B == NU then
				r = 0
			elseif B == NU and numseq then
				r = 0
			elseif (A == JL and (B == JL or B == JV or B == H2 or B == H3)) or ((A == JV or A == H2) and (B == JV or B == JT))
				or ((A == JT or A == H3) and B == JT) then
				r = 0
			elseif (KOREAN[A] and B == PO) or (A == PR and KOREAN[B]) then
				r = 0
			elseif ALPHA[A] and ALPHA[B] then
				r = 0
			elseif A == AP and aks(k) then
				r = 0
			elseif aks(k - 1) and (B == VF or B == VI) then
				r = 0
			elseif A == VI and aks(k - 2) and (B == AK or cpk[k] == DOTTED_CIRCLE) then
				r = 0
			elseif aks(k - 1) and aks(k) and after == VF then
				r = 0
			elseif A == IS and ALPHA[B] then
				r = 0
			elseif (ALNUM[A] and B == OP and not ea(k)) or (A == CP and not ea(k - 1) and ALNUM[B]) then
				r = 0
			elseif A == RI and B == RI and odd_ri then
				r = 0
			elseif B == EM and (A == EB or has(k - 1, F.pict_cn)) then
				r = 0
			else
				r = 1
			end
			out[end_of_a] = r
		end
		numseq, numseq_before = B == NU or ((B == SY or B == IS) and numseq), numseq
		odd_ri = B == RI and not odd_ri
	end
	if nb > MOST_KEPT then e, fl, cpk, last, ends_in_zwj = {}, {}, {}, {}, {} end
	if cps[1] then out[#cps] = M.MANDATORY end
	return out
end

return M
