-- Script itemization: the Script property (for the version in script_data)
-- and the division of text into runs of one script for shaping.
--
-- script.of(cp) -> tag
--   The Script of cp as an ISO 15924 tag: "Latn", "Hira", ..., "Zyyy"
--   (Common), "Zinh" (Inherited) or "Zzzz" (Unknown: unassigned and
--   private use code points).
-- script.runs(cps, first, last) -> { { first, last, script }, ... }
--   cps[first..last] as maximal runs of one script, in logical order. Code
--   points whose script isn't a real one (Zyyy, Zinh, Zzzz) join the run of
--   the code point before them, or at the start of the text the run of the
--   first real script after them. A paired bracket (Bidi_Paired_Bracket,
--   under canonical equivalence) of script Common takes the script of the
--   run its opening bracket was in, so "(" and ")" around text of another
--   script stay with the text outside. A run whose code points are all of
--   unreal scripts has script "Zyyy". This is the algorithm of ICU's
--   UScriptRun and Pango's pango-script.c.
--
-- Only the Script property is used, not Script_Extensions: as in ICU and
-- Pango, a Common or Inherited character takes the script of its
-- neighbors whatever its extensions say. Itemize within each bidi run
-- (bidi.runs) rather than across them, so that a Common character between
-- runs of different direction resolves within its own run.
local data = require("unicode.script_data")
local brackets = require("unicode.brackets_data")

local M = {}

local floor = math.floor
local starts, values, tags = data.starts, data.values, data.tags
local nranges = #starts

local index = {}
for i, tag in ipairs(tags) do index[tag] = i end
local COMMON, INHERITED, UNKNOWN = index.Zyyy, index.Zinh, index.Zzzz

local function lookup(cp)
	local lo, hi = 1, nranges
	while lo < hi do
		local mid = floor((lo + hi + 1) / 2)
		if starts[mid] <= cp then lo = mid else hi = mid - 1 end
	end
	return values[lo]
end

-- Memo of looked-up script indices; filled up front for Latin-1.
local cache = {}
for cp = 0, 255 do cache[cp] = lookup(cp) end

local function script_index(cp)
	local s = cache[cp]
	if not s then
		s = lookup(cp)
		cache[cp] = s
	end
	return s
end

function M.of(cp)
	return tags[script_index(cp)]
end

local function real(s)
	return s ~= COMMON and s ~= INHERITED and s ~= UNKNOWN
end

function M.runs(cps, first, last)
	local opening, closing = brackets.opening, brackets.closing
	local runs = {}
	-- Open brackets not yet closed: the canonical closing bracket each
	-- expects, and the script of the run it was in.
	local stack_close, stack_script, sp = {}, {}, 0
	local i = first
	while i <= last do
		local run_first = i
		local cur = COMMON
		-- Brackets above start_sp were pushed while this run's script was
		-- still unknown.
		local start_sp = sp
		while i <= last do
			local cp = cps[i]
			local sc = script_index(cp)
			local close
			if sc == COMMON then
				local o = opening[cp]
				if o then
					sp = sp + 1
					stack_close[sp], stack_script[sp] = o, cur
				else
					close = closing[cp]
					if close then
						while sp > 0 and stack_close[sp] ~= close do sp = sp - 1 end
						if sp < start_sp then start_sp = sp end
						if sp > 0 then sc = stack_script[sp] end
					end
				end
			end
			if real(cur) and real(sc) and cur ~= sc then break end
			if not real(cur) and real(sc) then
				cur = sc
				for j = start_sp + 1, sp do stack_script[j] = cur end
				start_sp = sp
			end
			if close and sp > 0 then
				sp = sp - 1
				if sp < start_sp then start_sp = sp end
			end
			i = i + 1
		end
		runs[#runs + 1] = { first = run_first, last = i - 1, script = tags[cur] }
	end
	return runs
end

return M
