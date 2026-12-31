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
local utf8 = require("unicode.utf8")

--: LocaleDataSource = { root = String, read = Function({ String }, { Optional(String) }) }
--: ComposeParseOptions = { locale = String, source = Optional(LocaleDataSource), home = Optional(String), read = Function({ String }, { Optional(String) }) }
--: Token = { kind = String, value = String }
-- What a keysym leads to: more of the sequence (next), or the result.
--: Node = { next = Optional(Map(Number, Node)), text = Optional(String), sym = Optional(Number) }
--: ComposeTable = { root = Map(Number, Node) }

local M = {}

local MAX_LHS, MAX_INCLUDE_DEPTH, MAX_STRING, MAX_ERRORS = 10, 5, 255, 10
local FALLBACK_LOCALE = "en_US.UTF-8"

-- In a file of "LEFT: RIGHT" lines, the value matching name on one side
-- (resolve_name).
local function resolve_name(source, file, name, right_to_left)
	--: is(source, Optional(LocaleDataSource))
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
	--: is(locale, String)
	--: returns(String)
	local name = resolve_name(source, "locale.alias", locale, false) or locale
	local codeset = name:match("^[^.@]*%.([^@]*)")
	if codeset and codeset:lower():gsub("[^%w]", "") ~= "utf8" then
		name = name:gsub("%.[^@]*", ".UTF-8", 1)
		name = resolve_name(source, "locale.alias", name, false) or name
	end
	return name
end

-- The locale's Compose file path (get_locale_compose_file_path).
local function locale_file(source, locale)
	--: is(source, LocaleDataSource)
	--: returns(Optional(String))
	if locale == "C" then locale = FALLBACK_LOCALE end
	local rel = resolve_name(source, "compose.dir", locale, true)
		or resolve_name(source, "compose.dir", FALLBACK_LOCALE, true)
	if not rel then return nil end
	if rel:sub(1, 1) == "/" then return rel end
	return source.root .. "/" .. rel
end

function M.find_locale_compose_file(source, locale)
	return locale_file(source, resolve_locale(source, locale))
end

-- Parsing ----------------------------------------------------------------

local MODIFIERS = { Shift = true, Ctrl = true, Alt = true, Meta = true, Lock = true, Caps = true }

-- Of the UTF-8 sequence that begins with byte c: its length, and the least
-- and greatest second byte; or nil when none does.
local function sequence(c)
	if c < 0x80 then return 1, 0x80, 0xbf end
	if c >= 0xc2 and c <= 0xdf then return 2, 0x80, 0xbf end
	if c >= 0xe0 and c <= 0xef then return 3, c == 0xe0 and 0xa0 or 0x80, c == 0xed and 0x9f or 0xbf end
	if c >= 0xf0 and c <= 0xf4 then return 4, c == 0xf0 and 0x90 or 0x80, c == 0xf4 and 0x8f or 0xbf end
	return nil, 0, 0
end

local function valid_utf8(s)
	--: is(s, String)
	--: returns(Boolean)
	local i = 1
	local c = s:byte(1)
	while c do
		local len, least, greatest = sequence(c)
		if not len then return false end
		for j = i + 1, i + len - 1 do
			local b = s:byte(j)
			if not b or b < least or b > greatest then return false end
			least, greatest = 0x80, 0xbf
		end
		i = i + len
		c = s:byte(i)
	end
	return true
end

-- The contents of a string literal from just after its opening quote:
-- value (nil when invalid) and the position after the closing quote.
local function string_token(line, pos)
	--: is(line, String)
	--: returns(Optional(String), Number)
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
		else
			-- Up to two hex or four octal digits. Without any the escape is
			-- unknown, and the backslash is dropped.
			local is_hex = c == "x" or c == "X"
			local from = is_hex and j + 2 or j + 1
			local _, last = line:find(is_hex and "^%x%x?" or "^[0-7][0-7]?[0-7]?[0-7]?", from)
			local code = last and tonumber(line:sub(from, last), is_hex and 16 or 8)
			if code and code > 0 and code < 256 then out[#out + 1] = string.char(code) end
			i = last and last + 1 or from
		end
	end
end

local function add_token(list, kind, value)
	--: is(list, List(Token))
	--: returns()
	list[#list + 1] = { kind = kind, value = value }
end

-- A line's tokens. kind: "keysym" (<name>), ":", "!", "~", "string", "ident",
-- "include" or "error"; value: what it holds, if anything.
local function tokens(line)
	--: is(line, String)
	--: returns(List(Token))
	local list, pos, n = {}, 1, #line
	--: is(list, List(Token))

	while true do
		pos = line:match("^[ \t\r\f\v]+()", pos) or pos
		if pos > n then break end
		local c = line:byte(pos)
		if c == 35 then break end -- #
		if c == 60 then -- <
			local close = line:find(">", pos + 1, true)
			if not close then
				add_token(list, "error", "")
				break
			end
			add_token(list, "keysym", line:sub(pos + 1, close - 1))
			pos = close + 1
		elseif c == 58 then add_token(list, ":", "") pos = pos + 1
		elseif c == 33 then add_token(list, "!", "") pos = pos + 1
		elseif c == 126 then add_token(list, "~", "") pos = pos + 1
		elseif c == 34 then
			local v, after = string_token(line, pos + 1)
			if not v then
				add_token(list, "error", "")
				break
			end
			add_token(list, "string", v)
			pos = after
		else
			local word = line:match("^[A-Za-z_][A-Za-z0-9_]*", pos)
			if not word then
				add_token(list, "error", "")
				break
			end
			add_token(list, word == "include" and "include" or "ident", word)
			pos = pos + #word
		end
	end
	return list
end

-- The path of an include line (after "include"), with %-expansions, or nil.
local function include_path(line, ctx)
	--: is(line, String)
	--: is(ctx, ComposeParseOptions)
	--: returns(Optional(String))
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
	--: is(root, Map(Number, Node))
	--: returns()
	local nodes = root
	for i, ks in ipairs(lhs) do
		local node = nodes[ks]
		local following = i < #lhs and node and node.next
		if not following then
			local rest = { next = nil, text = text, sym = sym } --: is(rest, Node)
			for k = #lhs, i + 1, -1 do rest = { next = { [lhs[k] or 0] = rest }, text = nil, sym = nil } end
			nodes[ks] = rest
			return
		end
		nodes = following
	end
end

-- Productions of one line (the state machine of libxkbcommon's parse()).
-- Returns false on an error (counted), true otherwise.
local function line_productions(root, list)
	--: is(list, List(Token))
	--: returns(Boolean)
	local i, n = 1, #list
	while i <= n do
		local lhs, text, sym = {}, nil, nil
		-- Left-hand side: [modifiers] <keysym> ...
		while true do
			local t = list[i]
			if not t then return false end
			if t.kind == ":" then
				if #lhs == 0 then return true end
				i = i + 1
				break
			end
			if t.kind == "ident" and t.value == "None" then
				i = i + 1
				t = list[i]
			elseif t.kind == "!" or t.kind == "~" or t.kind == "ident" then
				while t and (t.kind == "!" or t.kind == "~" or t.kind == "ident") do
					if t.kind == "~" then
						i = i + 1
						t = list[i]
						if not t or t.kind ~= "ident" then return false end
					end
					if t.kind == "ident" and not MODIFIERS[t.value] then return false end
					i = i + 1
					t = list[i]
				end
			end
			if not t or t.kind ~= "keysym" then return false end
			local ks = keysyms.keysym_from_name(t.value)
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
			if t.kind == "string" then
				if text or #t.value > MAX_STRING then return true end
				text = t.value
			elseif t.kind == "ident" then
				local ks = keysyms.keysym_from_name(t.value)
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

-- Adds text's sequences to root; returns why not when it can't be used.
local function parse_into(root, text, ctx, depth)
	--: is(text, String)
	--: is(ctx, ComposeParseOptions)
	--: returns(Optional(String))
	if text:sub(1, 3) == "\239\187\191" then text = text:sub(4) end
	local errors = 0
	for line in text:gmatch("[^\n]*") do
		local list = tokens(line)
		if list[1] and list[1].kind == "include" then
			local path = include_path(line, ctx)
			if not path then
				errors = errors + 1
			else
				if depth >= MAX_INCLUDE_DEPTH then return "Compose include depth exceeded" end
				local sub = ctx.read(path)
				if not sub then return "cannot read included Compose file " .. path end
				local err = parse_into(root, sub, ctx, depth + 1)
				if err then return err end
			end
		else
			if not line_productions(root, list) then errors = errors + 1 end
		end
		if errors > MAX_ERRORS then return "too many errors in Compose file" end
	end
	return nil
end

local ComposeState = {}
ComposeState.__index = ComposeState

function M.parse_compose_file(text, opts)
	--: is(opts, ComposeParseOptions)
	--: is(text, String)
	--: returns(Optional(ComposeTable), Optional(String))
	local ctx = { home = opts.home, source = opts.source, read = opts.read, locale = resolve_locale(opts.source, opts.locale) }
	--: is(ctx, ComposeParseOptions)
	local root = {}
	local err = parse_into(root, text, ctx, 0)
	if err then return nil, err end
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

-- Combining mark and spacing form by dead keysym name. Without a spacing form
-- it is NBSP + the combining mark.
--: Dead = { Optional(Number), Optional(Number) }
local DEAD = {
	grave = { 0x300, 0x60 }, acute = { 0x301, 0xb4 }, circumflex = { 0x302, 0x5e }, tilde = { 0x303, 0x7e },
	macron = { 0x304, 0xaf }, breve = { 0x306, 0x2d8 }, abovedot = { 0x307, nil }, diaeresis = { 0x308, 0xa8 },
	abovering = { 0x30a, 0x2da }, hook = { 0x309, 0x2c0 }, doubleacute = { 0x30b, 0x2dd }, caron = { 0x30c, 0x2c7 },
	cedilla = { 0x327, 0xb8 }, ogonek = { 0x328, 0x2db }, iota = { 0x345, 0x37a }, voiced_sound = { 0x3099, nil },
	semivoiced_sound = { 0x309a, nil }, belowdot = { 0x323, nil }, horn = { 0x31b, nil },
	stroke = { 0x335, nil }, abovecomma = { 0x313, 0x2bc }, abovereversedcomma = { 0x314, nil },
	doublegrave = { 0x30f, nil }, belowring = { 0x325, 0x2f3 }, belowmacron = { 0x331, 0x2cd },
	belowcircumflex = { 0x32d, nil }, belowtilde = { 0x330, nil }, belowbreve = { 0x32e, nil },
	belowdiaeresis = { 0x324, nil }, invertedbreve = { 0x32f, nil }, belowcomma = { 0x326, nil },
	lowline = { 0x332, 0x5f }, aboveverticalline = { 0x30d, 0x2c8 }, belowverticalline = { 0x329, 0x2cc },
	longsolidusoverlay = { 0x338, nil }, a = { 0x363, nil }, A = { 0x363, nil }, e = { 0x364, nil },
	E = { 0x364, nil }, i = { 0x365, nil }, I = { 0x365, nil }, o = { 0x366, nil }, O = { 0x366, nil },
	u = { 0x367, nil }, U = { 0x367, nil }, small_schwa = { 0x1dea, nil }, capital_schwa = { 0x1dea, nil },
	hamza = { 0x654, 0x621 },
}
--: is(DEAD, Map(String, Dead))
local NO_MARK = { nil, nil }
--: is(NO_MARK, Dead)
local TILDE_GREEK = 0x342 -- dead_tilde on a Greek letter: perispomeni

local dead = nil -- by keysym
local data = nil -- input.compose_data, expanded
--: Range = { first = Number, last = Number }
--: Data = { ccc = Map(Number, Number), decomp = Map(Number, List(Number)), comp = Map(Number, Number), letters = List(Range), greek = List(Range) }

local function dead_keys()
	if dead then return dead end
	local by_keysym = {}
	for name, ks in pairs(keysyms.keysyms_by_name) do
		if name:sub(1, 5) == "dead_" then by_keysym[ks] = by_keysym[ks] or DEAD[name:sub(6)] or NO_MARK end
	end
	for name, v in pairs(DEAD) do
		local ks = keysyms.keysyms_by_name["dead_" .. name]
		if ks then by_keysym[ks] = v end
	end
	dead = by_keysym
	return by_keysym
end

local function in_ranges(ranges, cp)
	--: is(ranges, List(Range))
	--: returns(Boolean)
	for _, range in ipairs(ranges) do
		if cp >= range.first and cp <= range.last then return true end
	end
	return false
end

local function ranges_of(bounds)
	local ranges = {}
	--: is(ranges, List(Range))
	for i = 1, #bounds, 2 do ranges[#ranges + 1] = { first = assert(bounds[i]), last = assert(bounds[i + 1]) } end
	return ranges
end

local function load_data()
	if data then return data end
	local raw = require("input.compose_data")
	local ccc, decomp, comp = {}, {}, {}
	local t = raw.ccc
	for i = 1, #t, 3 do
		local first, count, class = t[i], t[i + 1], t[i + 2]
		assert(first and count and class)
		for k = 0, count - 1 do ccc[first + k] = class end
	end
	t = raw.decompositions
	local i = 1
	while i <= #t do
		local cp, n = t[i], t[i + 1]
		assert(cp and n)
		decomp[cp] = { unpack(t, i + 2, i + 1 + n) }
		i = i + 2 + n
	end
	t = raw.compositions
	for j = 1, #t, 3 do
		local first, second = t[j], t[j + 1]
		assert(first and second)
		comp[first * 0x200000 + second] = t[j + 2]
	end
	local expanded = { ccc = ccc, decomp = decomp, comp = comp, letters = ranges_of(raw.letters), greek = ranges_of(raw.greek) }
	--: is(expanded, Data)
	data = expanded
	return expanded
end

local SBASE, LBASE, VBASE, TBASE, LCOUNT, VCOUNT, TCOUNT = 0xac00, 0x1100, 0x1161, 0x11a7, 19, 21, 28
local NCOUNT = VCOUNT * TCOUNT

local function decompose(cp, out, d)
	--: is(d, Data)
	--: returns()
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
	--: is(d, Data)
	--: returns(Optional(Number))
	local l, v = a - LBASE, b - VBASE
	if l >= 0 and l < LCOUNT and v >= 0 and v < VCOUNT then return SBASE + (l * VCOUNT + v) * TCOUNT end
	local s, t = a - SBASE, b - TBASE
	if s >= 0 and s < LCOUNT * NCOUNT and s % TCOUNT == 0 and t > 0 and t < TCOUNT then return a + t end
	return d.comp[a * 0x200000 + b]
end

-- The NFC form of a list of code points, as UTF-8 (UAX #15).
local function nfc(cps)
	local d = load_data()
	local decomposed = {}
	for _, cp in ipairs(cps) do decompose(cp, decomposed, d) end
	-- Canonical ordering: a stable sort of each run of non-starters.
	local s = {}
	for _, cp in ipairs(decomposed) do
		local class, at = d.ccc[cp] or 0, #s + 1
		local before = s[at - 1]
		while class ~= 0 and before and (d.ccc[before] or 0) > class do
			at = at - 1
			before = s[at - 1]
		end
		table.insert(s, at, cp)
	end
	-- Canonical composition: each character joins the last starter unless
	-- a character between them has class 0 or one not below its own.
	local out, starter, starter_at, last = {}, nil, 0, 0
	for _, cp in ipairs(s) do
		local c = d.ccc[cp] or 0
		local composite = starter and (#out == starter_at or (last ~= 0 and last < c)) and compose_pair(starter, cp, d)
		if composite then
			out[starter_at], starter = composite, composite
		else
			out[#out + 1] = cp
			if c == 0 then starter, starter_at = cp, #out end
			last = c
		end
	end
	local parts = {}
	for i, cp in ipairs(out) do parts[i] = utf8.encode_code_point(cp) end
	return table.concat(parts)
end

local function control(cp)
	return cp < 0x20 or (cp >= 0x7f and cp <= 0x9f)
end

-- A sequence of keysyms by GTK's dead-key rules: "composing" while it is
-- dead keys only, "composed" and its text for dead keys and one more key,
-- nil otherwise.
local function compose_dead(seq)
	local keys, last = {}, nil
	for i, ks in ipairs(seq) do
		local key = dead_keys()[ks]
		if key then
			keys[i] = key
		elseif i == 1 or i < #seq then
			return nil
		else
			last = ks
		end
	end
	if not last then return "composing" end
	local ch = keysyms.code_point_from_keysym(last) or 0
	local d = load_data()
	if ch ~= 0 and in_ranges(d.letters, ch) then
		local cps = { ch }
		for _, key in ipairs(keys) do
			local mark = key[1]
			if mark == 0x303 and in_ranges(d.greek, ch) then mark = TILDE_GREEK end
			if mark then table.insert(cps, 2, mark) end
		end
		return "composed", nfc(cps)
	end
	local parts = {}
	for _, key in ipairs(keys) do
		local mark, spacing = key[1], key[2]
		if spacing then
			parts[#parts + 1] = utf8.encode_code_point(spacing)
		elseif mark then
			parts[#parts + 1] = utf8.encode_code_point(0xa0) .. utf8.encode_code_point(mark)
		end
	end
	if ch ~= 0 and ch ~= 0x20 and not control(ch) then parts[#parts + 1] = utf8.encode_code_point(ch) end
	return "composed", table.concat(parts)
end

-- States -------------------------------------------------------------------

function M.create_state(table_)
	--: is(table_, Optional(ComposeTable))
	--: returns(ComposeState)
	return setmetatable({ root = table_ and table_.root or {}, seq = {} }, ComposeState)
end

-- Sequences follow the table's (libxkbcommon's xkb_compose_state_feed);
-- one the table doesn't hold is tried by the dead-key rules.
function ComposeState:feed(ks)
	if keysyms.is_modifier(ks) then return "ignored" end
	local seq = {}
	for i, v in ipairs(self.seq) do seq[i] = v end
	seq[#seq + 1] = ks
	local nodes, node = self.root, nil
	for _, k in ipairs(seq) do
		node = nodes and nodes[k]
		nodes = node and node.next
	end
	if node and node.next then
		self.seq = seq
		return "composing"
	elseif node then
		self.seq = {}
		return "composed", node.text or (node.sym and keysyms.text_from_keysym(node.sym)), node.sym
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

function ComposeState:reset()
	self.seq = {}
end

return M
