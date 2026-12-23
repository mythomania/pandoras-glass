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

local DOTTED_CIRCLE = 0x25CC

-- Break values: after a code point, no break, a break opportunity, or a
-- mandatory break.
M.NONE, M.ALLOWED, M.MANDATORY = 0, 1, 2

local ascii = {}

-- The table value (class * 32 + flags) of code point cp.
local function lookup(cp)
	local lo, hi = 1, nranges
	while lo < hi do
		local mid = floor((lo + hi + 1) / 2)
		if starts[mid] <= cp then lo = mid else hi = mid - 1 end
	end
	return values[lo]
end
for cp = 0, 127 do ascii[cp] = lookup(cp) end

local function value(cp)
	if cp < 128 then return ascii[cp] end
	return lookup(cp)
end

-- The Line_Break class number of cp, unresolved.
function M.class(cp)
	return floor(value(cp) / 32)
end

local function set(...)
	local s = {}
	for _, c in ipairs({ ... }) do s[c] = true end
	return s
end

local HARD = set(C.BK, C.CR, C.LF, C.NL)
local NO_BASE = set(C.BK, C.CR, C.LF, C.NL, C.SP, C.ZW)
local CLOSE_LB13 = set(C.CL, C.CP, C.EX, C.SY)
local LB15A_BEFORE = set(C.BK, C.CR, C.LF, C.NL, C.OP, C.QU, C.GL, C.SP, C.ZW)
local LB15B_AFTER = set(C.SP, C.GL, C.WJ, C.CL, C.QU, C.CP, C.EX, C.IS, C.SY, C.BK, C.CR, C.LF, C.NL, C.ZW)
local LB20A_BEFORE = set(C.BK, C.CR, C.LF, C.NL, C.SP, C.ZW, C.CB, C.GL)
local NONSTART = set(C.BA, C.HH, C.HY, C.NS)
local ALPHA = set(C.AL, C.HL)
local IDEO = set(C.ID, C.EB, C.EM)
local AFFIX = set(C.PR, C.PO)
local KOREAN = set(C.JL, C.JV, C.JT, C.H2, C.H3)
local ALNUM = set(C.AL, C.HL, C.NU)

-- Break values after each code point of cps[1..n] (a list of code
-- points): out[i] is M.NONE, M.ALLOWED or M.MANDATORY for the position
-- between cps[i] and cps[i + 1], and out[n] is M.MANDATORY (rule LB3).
function M.breaks(cps, n, out)
	local XX, BK, CR, LF, NL, SP, ZW, WJ, GL, CM, ZWJ, SA, SG, AI, CJ, CB = C.XX, C.BK, C.CR, C.LF, C.NL, C.SP, C.ZW,
		C.WJ, C.GL, C.CM, C.ZWJ, C.SA, C.SG, C.AI, C.CJ, C.CB
	local AL, HL, NU, ID, EB, EM, OP, CL, CP, QU, EX, IS, SY, NS, BA, BB = C.AL, C.HL, C.NU, C.ID, C.EB, C.EM, C.OP,
		C.CL, C.CP, C.QU, C.EX, C.IS, C.SY, C.NS, C.BA, C.BB
	local B2, HY, HH, IN, PR, PO, JL, JV, JT, H2, H3, RI, AK, AP, AS, VI, VF = C.B2, C.HY, C.HH, C.IN, C.PR, C.PO, C.JL,
		C.JV, C.JT, C.H2, C.H3, C.RI, C.AK, C.AP, C.AS, C.VI, C.VF
	n = n or #cps
	out = out or {}
	if n == 0 then return out end
	-- The sequence of bases after rule LB9 (a code point with the combining
	-- marks and joiners that follow it): for base k, its first code point
	-- first[k], its class after LB1 and LB10 e[k], and its flags fl[k].
	local first, e, fl, cpk = {}, {}, {}, {}
	local nb = 0
	local base_raw
	for i = 1, n do
		local cp = cps[i]
		local v = value(cp)
		local cls, flags = floor(v / 32), v % 32
		if cls == AI or cls == SG or cls == XX then
			cls = AL
		elseif cls == SA then
			cls = (floor(flags / F.mark) % 2 == 1) and CM or AL
		elseif cls == CJ then
			cls = NS
		end
		if (cls == CM or cls == ZWJ) and base_raw and not NO_BASE[base_raw] then
			out[i - 1] = M.NONE
		else
			nb = nb + 1
			first[nb] = i
			base_raw = cls
			if cls == CM or cls == ZWJ then
				-- LB10: the properties of U+0041.
				cls, flags, cp = AL, 0, 0x41
			end
			e[nb], fl[nb], cpk[nb] = cls, flags, cp
		end
	end
	local function ea(k) return floor(fl[k] / F.east_asian) % 2 == 1 end
	local function pi(k) return floor(fl[k] / F.pi) % 2 == 1 end
	local function pf(k) return floor(fl[k] / F.pf) % 2 == 1 end
	local function pict_cn(k) return floor(fl[k] / F.pict_cn) % 2 == 1 end
	local function aks(k) return e[k] == AK or e[k] == AS or cpk[k] == DOTTED_CIRCLE end
	-- lastnonsp[k]: the last base at or before k that is not SP, or 0.
	-- numseq[k]: base k ends a sequence NU (SY | IS)*. ris[k]: the number of
	-- RI bases ending at k.
	local lastnonsp, numseq, ris = {}, {}, {}
	for k = 1, nb do
		local c = e[k]
		lastnonsp[k] = c == SP and (lastnonsp[k - 1] or 0) or k
		numseq[k] = c == NU or ((c == SY or c == IS) and numseq[k - 1] == true)
		ris[k] = c == RI and (ris[k - 1] or 0) + 1 or 0
	end
	for k = 2, nb do
		local A, B = e[k - 1], e[k]
		local before = k > 2 and e[k - 2] or nil
		local after = k < nb and e[k + 1] or nil
		local j = lastnonsp[k - 1]
		local J = j > 0 and e[j] or nil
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
		elseif M.class(cps[first[k] - 1]) == ZWJ then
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
		elseif J == QU and pi(j) and (j == 1 or LB15A_BEFORE[e[j - 1]]) then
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
		elseif B == QU and (after == nil or not ea(k + 1)) then
			r = 0
		elseif A == QU and not ea(k) then
			r = 0
		elseif A == QU and (k == 2 or not ea(k - 2)) then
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
		elseif AFFIX[B] and (((A == CL or A == CP) and before ~= nil and numseq[k - 2]) or numseq[k - 1]) then
			r = 0
		elseif AFFIX[A] and B == OP and (after == NU or (after == IS and k + 2 <= nb and e[k + 2] == NU)) then
			r = 0
		elseif (AFFIX[A] or A == HY or A == IS) and B == NU then
			r = 0
		elseif B == NU and numseq[k - 1] then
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
		elseif A == VI and before ~= nil and aks(k - 2) and (B == AK or cpk[k] == DOTTED_CIRCLE) then
			r = 0
		elseif aks(k - 1) and aks(k) and after == VF then
			r = 0
		elseif A == IS and ALPHA[B] then
			r = 0
		elseif (ALNUM[A] and B == OP and not ea(k)) or (A == CP and not ea(k - 1) and ALNUM[B]) then
			r = 0
		elseif A == RI and B == RI and ris[k - 1] % 2 == 1 then
			r = 0
		elseif B == EM and (A == EB or pict_cn(k - 1)) then
			r = 0
		else
			r = 1
		end
		out[first[k] - 1] = r
	end
	out[n] = 2
	return out
end

return M
