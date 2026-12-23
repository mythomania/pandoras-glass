-- Compose files (XCompose(5), text format v1) and the compose/dead-key
-- state machine, following libxkbcommon's src/compose.
--
--   compose.parse(text, opts) -> table, or nil and why; opts: { locale (a
--     POSIX locale name), source, home (%H), read = function(path) -> text
--     or nil }
--   compose.locale_file(source, locale) -> the path of the locale's Compose
--     file, or nil
--   compose.state(table or nil) -> state (without a table, only the dead-key
--     rules below apply)
--   state:feed(keysym) -> status, text, keysym: status "ignored" (a
--     modifier keysym, which never affects a sequence), "nothing" (not part
--     of a sequence), "composing", "composed" (text: the result's string,
--     or its keysym's text; keysym: the result's keysym or nil) or
--     "canceled" (the keysym broke the sequence and is dropped)
--   state:reset()
--
-- A source is the X locale data: { root, read = function(name) -> text or
-- nil }, root the directory holding compose.dir, locale.alias and
-- <locale>/Compose files (%S), and read taking names relative to it.
--
-- A locale missing from compose.dir uses en_US.UTF-8's file, as
-- libxkbcommon does for installed locales. A locale with a legacy codeset
-- uses its UTF-8 variant (see resolve_locale).
local keysyms = require("input.keysyms")

local M = {}

local MAX_LHS, MAX_INCLUDE_DEPTH, MAX_STRING, MAX_ERRORS = 10, 5, 255, 10
local FALLBACK_LOCALE = "en_US.UTF-8"

-- In a file of "LEFT: RIGHT" lines, the value matching name on one side
-- (resolve_name).
local function resolve_name(source, file, name, right_to_left)
	local text = source and source.read(file)
	if not text then return nil end
	for line in text:gmatch("[^\n]+") do
		local left, right = line:match("^[ \t\r\f\v]*([^ \t\r\f\v:#][^ \t\r\n\f\v:]*):?[ \t\r\f\v]*([^ \t\r\n\f\v]*)")
		if left then
			if right_to_left then
				if right == name then return left end
			elseif left == name then
				return right
			end
		end
	end
end

-- The locale's name after locale.alias, with its codeset made UTF-8: text
-- comes out as UTF-8, so a legacy-encoded locale uses its UTF-8 variant's
-- Compose file (libxkbcommon reads only UTF-8 files and, for the same
-- reason, sends C to en_US.UTF-8).
local function resolve_locale(source, locale)
	local name = resolve_name(source, "locale.alias", locale, false) or locale
	local base, codeset, modifier = name:match("^([^.@]*)%.([^@]*)(.*)$")
	if codeset and codeset:lower():gsub("[^%w]", "") ~= "utf8" then
		name = base .. ".UTF-8" .. modifier
		name = resolve_name(source, "locale.alias", name, false) or name
	end
	return name
end

-- The locale's Compose file path (get_locale_compose_file_path).
local function locale_file(source, locale)
	if locale == "C" then locale = FALLBACK_LOCALE end
	local rel = resolve_name(source, "compose.dir", locale, true)
		or resolve_name(source, "compose.dir", FALLBACK_LOCALE, true)
	if not rel then return nil end
	if rel:sub(1, 1) == "/" then return rel end
	return source.root .. "/" .. rel
end

function M.locale_file(source, locale)
	return locale_file(source, resolve_locale(source, locale))
end

-- Parsing ----------------------------------------------------------------

local MODIFIERS = { Shift = true, Ctrl = true, Alt = true, Meta = true, Lock = true, Caps = true }

local function valid_utf8(s)
	local i, n = 1, #s
	while i <= n do
		local c = s:byte(i)
		local len
		if c < 0x80 then len = 1
		elseif c >= 0xc2 and c <= 0xdf then len = 2
		elseif c >= 0xe0 and c <= 0xef then len = 3
		elseif c >= 0xf0 and c <= 0xf4 then len = 4
		else return false end
		if i + len - 1 > n then return false end
		for j = i + 1, i + len - 1 do
			local b = s:byte(j)
			if b < 0x80 or b > 0xbf then return false end
		end
		local b2 = s:byte(i + 1)
		if (c == 0xe0 and b2 < 0xa0) or (c == 0xed and b2 > 0x9f) or (c == 0xf0 and b2 < 0x90)
			or (c == 0xf4 and b2 > 0x8f) then
			return false
		end
		i = i + len
	end
	return true
end

-- The contents of a string literal from just after its opening quote:
-- value (nil when invalid) and the position after the closing quote.
local function string_token(line, pos)
	local out, i = {}, pos
	while true do
		local j = line:find('[\\"]', i)
		if not j then return nil, #line + 1 end
		if j > i then out[#out + 1] = line:sub(i, j - 1) end
		if line:byte(j) == 34 then
			local s = table.concat(out)
			if not valid_utf8(s) then return nil, j + 1 end
			return s, j + 1
		end
		local c = line:sub(j + 1, j + 1)
		if c == "\\" or c == '"' then
			out[#out + 1] = c
			i = j + 2
		elseif c == "x" or c == "X" then
			local h = line:match("^%x%x?", j + 2)
			if h and tonumber(h, 16) ~= 0 then out[#out + 1] = string.char(tonumber(h, 16)) end
			i = j + 2 + (h and #h or 0)
		elseif c:match("[0-7]") then
			-- Up to four octal digits whose value stays below 256 (scanner_oct).
			local k, v, ok = j + 1, 0, true
			while k <= #line and k < j + 5 and line:sub(k, k):match("[0-7]") do
				if v < 32 then v = v * 8 + tonumber(line:sub(k, k)) else ok = false end
				k = k + 1
			end
			if ok and v ~= 0 then out[#out + 1] = string.char(v) end
			i = k
		else
			i = j + 1 -- unknown escape: the backslash is dropped
		end
	end
end

-- A line's tokens: { kind, value } with kind "keysym" (<name>), ":", "!",
-- "~", "string", "ident", "include" or "error".
local function tokens(line)
	local list, pos, n = {}, 1, #line
	while true do
		local s, e = line:find("^[ \t\r\f\v]+", pos)
		if s then pos = e + 1 end
		if pos > n then break end
		local c = line:byte(pos)
		if c == 35 then break end -- #
		if c == 60 then -- <
			local close = line:find(">", pos + 1, true)
			if not close then
				list[#list + 1] = { "error" }
				break
			end
			list[#list + 1] = { "keysym", line:sub(pos + 1, close - 1) }
			pos = close + 1
		elseif c == 58 then list[#list + 1] = { ":" } pos = pos + 1
		elseif c == 33 then list[#list + 1] = { "!" } pos = pos + 1
		elseif c == 126 then list[#list + 1] = { "~" } pos = pos + 1
		elseif c == 34 then
			local v, after = string_token(line, pos + 1)
			list[#list + 1] = v and { "string", v } or { "error" }
			if not v then break end
			pos = after
		else
			local word = line:match("^[A-Za-z_][A-Za-z0-9_]*", pos)
			if not word then
				list[#list + 1] = { "error" }
				break
			end
			list[#list + 1] = { word == "include" and "include" or "ident", word }
			pos = pos + #word
		end
	end
	return list
end

-- The path of an include line (after "include"), with %-expansions, or nil.
local function include_path(line, ctx)
	local q = line:match("^%s*include%s*\"()")
	if not q then return nil end
	local out, i = {}, q
	while true do
		local c = line:sub(i, i)
		if c == "" then return nil end
		if c == '"' then
			if not line:sub(i + 1):match("^%s*$") and not line:sub(i + 1):match("^%s*#") then return nil end
			return table.concat(out)
		end
		if c == "%" then
			local d = line:sub(i + 1, i + 1)
			local v
			if d == "%" then v = "%"
			elseif d == "H" then v = ctx.home
			elseif d == "L" then v = ctx.source and locale_file(ctx.source, ctx.locale)
			elseif d == "S" then v = ctx.source and ctx.source.root end
			if not v then return nil end
			out[#out + 1] = v
			i = i + 2
		else
			out[#out + 1] = c
			i = i + 1
		end
	end
end

local function add(root, lhs, text, sym)
	local node = root
	for i = 1, #lhs - 1 do
		local child = node[lhs[i]]
		if not child or child.leaf then
			child = {}
			node[lhs[i]] = child
		end
		node = child
	end
	local last = lhs[#lhs]
	local old = node[last]
	if old and old.leaf and old.text == text and old.sym == sym then return end
	node[last] = { leaf = true, text = text, sym = sym }
end

local parse_into

-- Productions of one line (the state machine of libxkbcommon's parse()).
-- Returns false on an error (counted), true otherwise.
local function line_productions(root, list)
	local i, n = 1, #list
	while i <= n do
		local lhs, text, sym = {}, nil, nil
		-- Left-hand side: [modifiers] <keysym> ...
		while true do
			local t = list[i]
			if not t then return false end
			if t[1] == ":" then
				if #lhs == 0 then return true end
				i = i + 1
				break
			end
			if t[1] == "ident" and t[2] == "None" then
				i = i + 1
				t = list[i]
			elseif t[1] == "!" or t[1] == "~" or t[1] == "ident" then
				while t and (t[1] == "!" or t[1] == "~" or t[1] == "ident") do
					if t[1] == "~" then
						i = i + 1
						t = list[i]
						if not t or t[1] ~= "ident" then return false end
					end
					if t[1] == "ident" and not MODIFIERS[t[2]] then return false end
					i = i + 1
					t = list[i]
				end
			end
			if not t or t[1] ~= "keysym" then return false end
			local ks = keysyms.from_name(t[2])
			if not ks or ks == 0 then return false end
			if #lhs >= MAX_LHS then return true end
			lhs[#lhs + 1] = ks
			i = i + 1
		end
		-- Right-hand side: STRING, keysym or STRING keysym.
		while true do
			local t = list[i]
			if not t then
				if text or sym then add(root, lhs, text, sym) end
				return true
			end
			i = i + 1
			if t[1] == "string" then
				if text or #t[2] > MAX_STRING then return true end
				text = t[2]
			elseif t[1] == "ident" then
				local ks = keysyms.from_name(t[2])
				if not ks or ks == 0 then return false end
				add(root, lhs, text, ks)
				break -- a new production may follow on the line
			else
				return false
			end
		end
	end
	return true
end

parse_into = function(root, text, ctx, depth)
	if text:sub(1, 3) == "\239\187\191" then text = text:sub(4) end
	local errors = 0
	for line in text:gmatch("[^\n]*") do
		local list = tokens(line)
		if list[1] and list[1][1] == "include" then
			local path = include_path(line, ctx)
			if not path then
				errors = errors + 1
			else
				if depth >= MAX_INCLUDE_DEPTH then return nil, "Compose include depth exceeded" end
				local sub = ctx.read(path)
				if not sub then return nil, "cannot read included Compose file " .. path end
				local ok, err = parse_into(root, sub, ctx, depth + 1)
				if not ok then return nil, err end
			end
		else
			if not line_productions(root, list) then errors = errors + 1 end
		end
		if errors > MAX_ERRORS then return nil, "too many errors in Compose file" end
	end
	return true
end

local State = {}
State.__index = State

function M.parse(text, opts)
	local ctx = { home = opts.home, source = opts.source, read = opts.read }
	ctx.locale = resolve_locale(opts.source, opts.locale)
	local root = {}
	local ok, err = parse_into(root, text, ctx, 0)
	if not ok then return nil, err end
	return { root = root }
end

-- Dead keys without a Compose sequence ----------------------------------
-- As GTK's GtkIMContextSimple (gtk_check_algorithmically,
-- no_sequence_matches, append_dead_key in GTK 4.24): dead keys followed by
-- a letter give the letter with each dead key's combining mark, innermost
-- (last typed) first, in NFC; followed by anything else they give their
-- spacing forms and that key's character (none for space or a control
-- character). A dead key is any keysym named dead_*; GTK's range test
-- leaves out the last few (dead_lowline and after).

-- Combining mark and spacing form by dead keysym name; a spacing form of
-- false means NBSP + the combining mark (Unicode has none).
local DEAD = {
	grave = { 0x300, 0x60 }, acute = { 0x301, 0xb4 }, circumflex = { 0x302, 0x5e }, tilde = { 0x303, 0x7e },
	macron = { 0x304, 0xaf }, breve = { 0x306, 0x2d8 }, abovedot = { 0x307, false }, diaeresis = { 0x308, 0xa8 },
	abovering = { 0x30a, 0x2da }, hook = { 0x309, 0x2c0 }, doubleacute = { 0x30b, 0x2dd }, caron = { 0x30c, 0x2c7 },
	cedilla = { 0x327, 0xb8 }, ogonek = { 0x328, 0x2db }, iota = { 0x345, 0x37a }, voiced_sound = { 0x3099, false },
	semivoiced_sound = { 0x309a, false }, belowdot = { 0x323, false }, horn = { 0x31b, false },
	stroke = { 0x335, false }, abovecomma = { 0x313, 0x2bc }, abovereversedcomma = { 0x314, false },
	doublegrave = { 0x30f, false }, belowring = { 0x325, 0x2f3 }, belowmacron = { 0x331, 0x2cd },
	belowcircumflex = { 0x32d, false }, belowtilde = { 0x330, false }, belowbreve = { 0x32e, false },
	belowdiaeresis = { 0x324, false }, invertedbreve = { 0x32f, false }, belowcomma = { 0x326, false },
	lowline = { 0x332, 0x5f }, aboveverticalline = { 0x30d, 0x2c8 }, belowverticalline = { 0x329, 0x2cc },
	longsolidusoverlay = { 0x338, false }, a = { 0x363, false }, A = { 0x363, false }, e = { 0x364, false },
	E = { 0x364, false }, i = { 0x365, false }, I = { 0x365, false }, o = { 0x366, false }, O = { 0x366, false },
	u = { 0x367, false }, U = { 0x367, false }, small_schwa = { 0x1dea, false }, capital_schwa = { 0x1dea, false },
	hamza = { 0x654, 0x621 },
}
local TILDE_GREEK = 0x342 -- dead_tilde on a Greek letter: perispomeni

local dead -- keysym -> { mark, spacing } or true (a dead key without a mark)
local data -- input.compose_data, expanded

local function dead_keys()
	if dead then return dead end
	dead = {}
	for name, ks in pairs(keysyms.names) do
		if name:sub(1, 5) == "dead_" then dead[ks] = dead[ks] or DEAD[name:sub(6)] or true end
	end
	for name, v in pairs(DEAD) do
		local ks = keysyms.names["dead_" .. name]
		if ks then dead[ks] = v end
	end
	return dead
end

local function in_ranges(ranges, cp)
	local lo, hi = 1, #ranges / 2
	while lo <= hi do
		local mid = math.floor((lo + hi) / 2)
		if cp < ranges[mid * 2 - 1] then hi = mid - 1
		elseif cp > ranges[mid * 2] then lo = mid + 1
		else return true end
	end
	return false
end

local function load_data()
	if data then return data end
	local raw = require("input.compose_data")
	local ccc, decomp, comp = {}, {}, {}
	local t = raw.ccc
	for i = 1, #t, 3 do
		for k = 0, t[i + 1] - 1 do ccc[t[i] + k] = t[i + 2] end
	end
	t = raw.decompositions
	local i = 1
	while i <= #t do
		local n = t[i + 1]
		decomp[t[i]] = { unpack(t, i + 2, i + 1 + n) }
		i = i + 2 + n
	end
	t = raw.compositions
	for j = 1, #t, 3 do comp[t[j] * 0x200000 + t[j + 1]] = t[j + 2] end
	data = { ccc = ccc, decomp = decomp, comp = comp, letters = raw.letters, greek = raw.greek }
	return data
end

local SBASE, LBASE, VBASE, TBASE, LCOUNT, VCOUNT, TCOUNT = 0xac00, 0x1100, 0x1161, 0x11a7, 19, 21, 28
local NCOUNT = VCOUNT * TCOUNT

local function decompose(cp, out, d)
	local s = cp - SBASE
	if s >= 0 and s < LCOUNT * NCOUNT then
		out[#out + 1] = LBASE + math.floor(s / NCOUNT)
		out[#out + 1] = VBASE + math.floor((s % NCOUNT) / TCOUNT)
		if s % TCOUNT ~= 0 then out[#out + 1] = TBASE + s % TCOUNT end
		return
	end
	local parts = d.decomp[cp]
	if not parts then
		out[#out + 1] = cp
		return
	end
	for _, p in ipairs(parts) do decompose(p, out, d) end
end

local function compose_pair(a, b, d)
	local l, v = a - LBASE, b - VBASE
	if l >= 0 and l < LCOUNT and v >= 0 and v < VCOUNT then return SBASE + (l * VCOUNT + v) * TCOUNT end
	local s, t = a - SBASE, b - TBASE
	if s >= 0 and s < LCOUNT * NCOUNT and s % TCOUNT == 0 and t > 0 and t < TCOUNT then return a + t end
	return d.comp[a * 0x200000 + b]
end

-- The NFC form of a list of code points, as UTF-8 (UAX #15).
local function nfc(cps)
	local d = load_data()
	local s = {}
	for _, cp in ipairs(cps) do decompose(cp, s, d) end
	-- Canonical ordering: a stable sort of each run of non-starters.
	for i = 2, #s do
		local j = i
		local c = d.ccc[s[j]] or 0
		while j > 1 and c ~= 0 and (d.ccc[s[j - 1]] or 0) > c do
			s[j], s[j - 1] = s[j - 1], s[j]
			j = j - 1
		end
	end
	-- Canonical composition: each character joins the last starter unless
	-- a character between them has class 0 or one not below its own.
	local out, starter, last = {}, nil, 0
	for _, cp in ipairs(s) do
		local c = d.ccc[cp] or 0
		local composite = starter and (#out == starter or (last ~= 0 and last < c)) and compose_pair(out[starter], cp, d)
		if composite then
			out[starter] = composite
		else
			out[#out + 1] = cp
			if c == 0 then starter = #out end
			last = c
		end
	end
	local parts = {}
	for i, cp in ipairs(out) do parts[i] = keysyms.utf8(cp) end
	return table.concat(parts)
end
M.nfc = nfc

local function control(cp)
	return cp < 0x20 or (cp >= 0x7f and cp <= 0x9f)
end

-- A sequence of keysyms by GTK's dead-key rules: "composing" while it is
-- dead keys only, "composed" and its text for dead keys and one more key,
-- nil otherwise.
local function compose_dead(seq)
	local deadk = dead_keys()
	local n, i = #seq, 0
	while i < n and deadk[seq[i + 1]] do i = i + 1 end
	if i == n then return "composing" end
	if i == 0 or i ~= n - 1 then return nil end
	local ch = keysyms.to_utf32(seq[n]) or 0
	local d = load_data()
	if ch ~= 0 and in_ranges(d.letters, ch) then
		local cps = { ch }
		for j = i, 1, -1 do
			local v = deadk[seq[j]]
			if v ~= true then
				local mark = v[1]
				if mark == 0x303 and in_ranges(d.greek, ch) then mark = TILDE_GREEK end
				cps[#cps + 1] = mark
			end
		end
		return "composed", nfc(cps)
	end
	local parts = {}
	for j = 1, i do
		local v = deadk[seq[j]]
		if v ~= true then
			if not v[2] then parts[#parts + 1] = keysyms.utf8(0xa0) end
			parts[#parts + 1] = keysyms.utf8(v[2] or v[1])
		end
	end
	if ch ~= 0 and ch ~= 0x20 and not control(ch) then parts[#parts + 1] = keysyms.utf8(ch) end
	return "composed", table.concat(parts)
end

-- States -------------------------------------------------------------------

function M.state(table_)
	return setmetatable({ root = table_ and table_.root or {}, seq = {} }, State)
end

-- Sequences follow the table's (libxkbcommon's xkb_compose_state_feed);
-- one the table doesn't hold is tried by the dead-key rules.
function State:feed(ks)
	if keysyms.is_modifier(ks) then return "ignored" end
	local seq = {}
	for i, v in ipairs(self.seq) do seq[i] = v end
	seq[#seq + 1] = ks
	local node = self.root
	for _, k in ipairs(seq) do
		if node.leaf then
			node = nil
			break
		end
		node = node[k]
		if not node then break end
	end
	if node and node.leaf then
		self.seq = {}
		return "composed", node.text or (node.sym and keysyms.to_utf8(node.sym)), node.sym
	elseif node then
		self.seq = seq
		return "composing"
	end
	local status, text = compose_dead(seq)
	if status == "composing" then
		self.seq = seq
		return status
	end
	self.seq = {}
	if status then return status, text end
	return #seq > 1 and "canceled" or "nothing"
end

function State:reset()
	self.seq = {}
end

return M
