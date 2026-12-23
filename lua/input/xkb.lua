-- XKB keymaps: the text format v1 reader (wl_keyboard.keymap), the keymap
-- model it produces and key lookup, following libxkbcommon
-- (src/xkbcomp/*.c, src/state.c).
--
--   xkb.parse(text) -> keymap or nil, err
--   keymap:lookup(keycode, mods, group) -> syms, level, layout: mods and
--     group effective (see effective and wrap_group)
--   keymap:effective(depressed, latched, locked) -> mods
--   keymap:wrap_group(group) -> group
--   keymap:vmod_mask(name) -> real modifiers of the virtual modifier, or nil
--
-- Model:
--   keys[keycode] = { groups = { { type, levels = { { keysym... }... } }... },
--     range = "wrap" | "clamp" | "redirect", redirect (0-based group),
--     repeats, modmap (real modifiers), vmodmap (modifier indices) }
--   types[i] = { mask, levels, entries = { { mask, level (0-based),
--     preserve }... } }, holding only the entries that can match
--   num_groups; canonical (the modifier bits a state keeps as they are);
--   mods = { { name, mapping }... } by modifier index - 1 (0-7 real, 8 on
--   virtual, in order of declaration).
--
-- Modifier masks are libxkbcommon's: bit i is modifier index i. A state's
-- masks (wl_keyboard.modifiers) keep the canonical bits - the real
-- modifiers and the bits virtual modifiers are mapped to, which in text
-- format v1 are real modifiers or, for a virtual modifier given a mapping
-- outside them (xkeyboard-config's Hyper=0x4000), its own bit - and other
-- virtual modifier bits are replaced by their mappings
-- (resolve_to_canonical_mods), so masks from any libxkbcommon version work.
local bit = require("bit")
local keysyms = require("input.keysyms")

local band, bor, bnot, lshift = bit.band, bit.bor, bit.bnot, bit.lshift

local M = {}
local Keymap = {}
Keymap.__index = Keymap

local REAL_NAMES = { "Shift", "Lock", "Control", "Mod1", "Mod2", "Mod3", "Mod4", "Mod5" }
local REAL_ALL = 0xff
local LOCK = 2

-- Lexer ----------------------------------------------------------------

local KEYWORDS = {}
for _, w in ipairs({ "xkb_keymap", "xkb_keycodes", "xkb_types", "xkb_symbols", "xkb_compatibility",
	"xkb_compatibility_map", "xkb_compat", "xkb_compat_map", "xkb_geometry", "xkb_semantics", "xkb_layout",
	"include", "override", "augment", "replace", "alternate", "virtual_modifiers", "type", "interpret",
	"action", "key", "alias", "group", "modmap", "mod_map", "modifier_map", "indicator", "shape", "keys", "row",
	"section", "overlay", "text", "outline", "solid", "logo", "virtual", "partial", "default", "hidden",
	"alphanumeric_keys", "modifier_keys", "keypad_keys", "function_keys", "alternate_group" }) do
	KEYWORDS[w] = true
end
local SYNONYMS = { xkb_compatibility_map = "xkb_compatibility", xkb_compat = "xkb_compatibility",
	xkb_compat_map = "xkb_compatibility", modmap = "modifier_map", mod_map = "modifier_map" }

local ESCAPES = { n = "\n", t = "\t", r = "\r", b = "\b", f = "\f", v = "\v", e = "\27", ["\\"] = "\\", ['"'] = '"' }

local function string_literal(s)
	local out, i = {}, 1
	while i <= #s do
		local c = s:sub(i, i)
		if c ~= "\\" then
			local j = s:find("\\", i, true) or #s + 1
			out[#out + 1] = s:sub(i, j - 1)
			i = j
		else
			local n = s:sub(i + 1, i + 1)
			if ESCAPES[n] then
				out[#out + 1] = ESCAPES[n]
				i = i + 2
			elseif n == "u" then
				local hexs, close = s:match("^{(%x+)()}", i + 2)
				if hexs then
					local cp = tonumber(hexs, 16)
					if cp > 0 and cp <= 0x10ffff then out[#out + 1] = keysyms.utf8(cp) end
					i = close + 1
				else
					i = i + 2
				end
			else
				-- Up to four octal digits, the value below 256 (scanner_oct).
				local j, v, ok = i + 1, 0, true
				while j <= #s and j < i + 5 and s:sub(j, j):match("[0-7]") do
					if v < 32 then v = v * 8 + tonumber(s:sub(j, j)) else ok = false end
					j = j + 1
				end
				if j > i + 1 and ok and v ~= 0 then out[#out + 1] = string.char(v) end
				i = math.max(j, i + 1)
			end
		end
	end
	return table.concat(out)
end

-- Tokens as parallel arrays: kinds (a punctuation character, a keyword,
-- "str", "kname", "int", "digit", "float" or "ident") and values.
local function lex(text)
	local kinds, vals, n = {}, {}, 0
	local pos, len = 1, #text
	local find, sub, byte = string.find, string.sub, string.byte
	while true do
		local s, e = find(text, "^[ \t\r\n\f\v]+", pos)
		if s then pos = e + 1 end
		if pos > len then break end
		local c = byte(text, pos)
		if c == 35 or (c == 47 and byte(text, pos + 1) == 47) then -- # or //
			local nl = find(text, "\n", pos, true)
			pos = nl and nl + 1 or len + 1
		elseif sub(text, pos, pos + 2) == "\226\128\142" or sub(text, pos, pos + 2) == "\226\128\143" then
			pos = pos + 3 -- U+200E, U+200F
		else
			n = n + 1
			if c == 34 then -- "
				local j = pos + 1
				while true do
					local q = find(text, '[\\"\n]', j)
					if not q or byte(text, q) == 10 then return nil, "unterminated string literal" end
					if byte(text, q) == 34 then
						kinds[n], vals[n] = "str", string_literal(sub(text, pos + 1, q - 1))
						pos = q + 1
						break
					end
					j = q + 2
				end
			elseif c == 60 then -- <
				local _, qe = find(text, "^[!-=?-~]*>", pos + 1)
				if not qe then return nil, "unterminated key name literal" end
				kinds[n], vals[n] = "kname", sub(text, pos + 1, qe - 1)
				pos = qe + 1
			else
				local w, we = nil, nil
				s, we, w = find(text, "^([A-Za-z_][A-Za-z0-9_]*)", pos)
				if s then
					local lw = w:lower()
					if KEYWORDS[lw] then
						kinds[n], vals[n] = SYNONYMS[lw] or lw, w
					else
						kinds[n], vals[n] = "ident", w
					end
					pos = we + 1
				else
					s, we, w = find(text, "^0[xX](%x+)", pos)
					if s then
						kinds[n], vals[n] = "int", tonumber(w, 16)
						pos = we + 1
					else
						s, we, w = find(text, "^(%d+)", pos)
						if s then
							local f, fe = find(text, "^%.%d*", we + 1)
							if f then
								kinds[n], vals[n] = "float", tonumber(sub(text, pos, fe)) or 0
								pos = fe + 1
							else
								kinds[n], vals[n] = #w == 1 and "digit" or "int", tonumber(w)
								pos = we + 1
							end
						elseif find(text, "^[;{}=%[%]().,+%-*/!~]", pos) then
							kinds[n] = sub(text, pos, pos)
							pos = pos + 1
						else
							return nil, "unrecognized token at byte " .. pos
						end
					end
				end
			end
		end
	end
	n = n + 1
	kinds[n] = "eof"
	return kinds, vals
end

-- Parser ---------------------------------------------------------------
-- Expressions are tables { t = kind, ... }:
--   int (v), float, str (v), kname (v), ident (v), field (elem, field),
--   index (elem, field, index), call (name, args), add/sub/mul/div (a, b),
--   neg/pos/not/inv (a), assign (lhs, rhs), actions (list),
--   keysyms (levels: lists of keysyms), action_list (levels).

local P = {}
P.__index = P

local function perr(p, msg)
	error({ xkb = msg .. " (token " .. p.i .. ": " .. tostring(p.vals[p.i] or p.kinds[p.i]) .. ")" }, 0)
end

function P:peek(k) return self.kinds[self.i + (k or 0)] end
function P:next()
	local i = self.i
	self.i = i + 1
	return self.kinds[i], self.vals[i]
end
function P:accept(kind)
	if self.kinds[self.i] == kind then
		self.i = self.i + 1
		return true
	end
end
function P:expect(kind)
	if self.kinds[self.i] ~= kind then perr(self, "expected " .. kind) end
	local v = self.vals[self.i]
	self.i = self.i + 1
	return v
end

-- FieldSpec: an identifier or one of the keywords that name elements.
local ELEMENTS = { action = true, interpret = true, type = true, key = true, group = true, modifier_map = true,
	indicator = true, shape = true, row = true, section = true, text = true, default = true }

function P:fieldspec()
	local k, v = self:peek(), self.vals[self.i]
	if k == "ident" or ELEMENTS[k] then
		self.i = self.i + 1
		return v
	end
	perr(self, "expected a name")
end

function P:lhs()
	local a = self:fieldspec()
	local elem, field = nil, a
	if self:accept(".") then elem, field = a, self:fieldspec() end
	if self:accept("[") then
		local idx = self:expr()
		self:expect("]")
		return { t = "index", elem = elem, field = field, index = idx }
	end
	if elem then return { t = "field", elem = elem, field = field } end
	return { t = "ident", v = field, field = field }
end

function P:exprlist(close)
	local list = {}
	if self:peek() == close then return list end
	repeat list[#list + 1] = self:expr() until not self:accept(",")
	return list
end

function P:term()
	local k = self:peek()
	if k == "-" then self.i = self.i + 1 return { t = "neg", a = self:term() } end
	if k == "+" then self.i = self.i + 1 return { t = "pos", a = self:term() } end
	if k == "!" then self.i = self.i + 1 return { t = "not", a = self:term() } end
	if k == "~" then self.i = self.i + 1 return { t = "inv", a = self:term() } end
	if k == "(" then
		self.i = self.i + 1
		local e = self:expr()
		self:expect(")")
		return e
	end
	if k == "{" then
		self.i = self.i + 1
		local list = self:exprlist("}")
		self:expect("}")
		return { t = "actions", list = list }
	end
	if k == "int" or k == "digit" then
		local _, v = self:next()
		return { t = "int", v = v }
	end
	if k == "float" then self.i = self.i + 1 return { t = "float" } end
	if k == "str" then local _, v = self:next() return { t = "str", v = v } end
	if k == "kname" then local _, v = self:next() return { t = "kname", v = v } end
	if (k == "ident" or ELEMENTS[k]) and self:peek(1) == "(" then
		local name = self:fieldspec()
		self.i = self.i + 1
		local args = self:exprlist(")")
		self:expect(")")
		return { t = "call", name = name, args = args }
	end
	return self:lhs()
end

local BINARY = { ["+"] = { 1, "add" }, ["-"] = { 1, "sub" }, ["*"] = { 2, "mul" }, ["/"] = { 2, "div" } }

function P:binary(min)
	local a = self:term()
	while true do
		local op = BINARY[self:peek()]
		if not op or op[1] < min then break end
		self.i = self.i + 1
		a = { t = op[2], a = a, b = self:binary(op[1] + 1) }
	end
	return a
end

function P:expr()
	local e = self:binary(1)
	if self:peek() == "=" and (e.t == "ident" or e.t == "field" or e.t == "index") then
		self.i = self.i + 1
		return { t = "assign", lhs = e, rhs = self:expr() }
	end
	return e
end

-- A keysym literal (KeySymLit or STRING), or nil when the next token is not one.
function P:keysym()
	local k, v = self:peek(), self.vals[self.i]
	if k == "ident" and self:peek(1) ~= "(" then
		self.i = self.i + 1
		local lv = v:lower()
		if lv == "any" or lv == "nosymbol" then return 0 end
		if lv == "none" or lv == "voidsymbol" then return 0xffffff end
		return keysyms.from_name(v) or 0
	elseif k == "section" then
		self.i = self.i + 1
		return 0xa7
	elseif k == "digit" then
		self.i = self.i + 1
		return 0x30 + v
	elseif k == "int" then
		self.i = self.i + 1
		return v <= 0x1fffffff and v or 0
	elseif k == "str" then
		self.i = self.i + 1
		local cp, rest = nil, nil
		for c in v:gmatch("[%z\1-\127\194-\244][\128-\191]*") do
			if cp then rest = true break end
			cp = c
		end
		if not cp or rest then return 0 end
		local b1, n = cp:byte(1), #cp
		local value = n == 1 and b1 or band(b1, lshift(1, 7 - n) - 1)
		for j = 2, n do value = value * 64 + band(cp:byte(j), 0x3f) end
		return keysyms.from_utf32(value)
	end
end

-- [ level, level... ] where a level is a keysym, a string, { keysyms },
-- an action, { actions } or {}. Returns { t = "keysyms" | "action_list",
-- levels }; keysym levels are lists without NoSymbol.
function P:bracket_list()
	self:expect("[")
	local levels, actions = {}, false
	if self:peek() ~= "]" then
		repeat
			local k = self:peek()
			local level = {}
			if k == "{" then
				self.i = self.i + 1
				if self:peek() ~= "}" then
					repeat
						local sym = self:keysym()
						if sym then
							if sym ~= 0 then level[#level + 1] = sym end
						else
							actions = true
							level[#level + 1] = self:term()
						end
					until not self:accept(",")
				end
				self:expect("}")
			else
				local sym = self:keysym()
				if sym then
					if sym ~= 0 then level[1] = sym end
				else
					actions = true
					level[1] = self:term()
				end
			end
			levels[#levels + 1] = level
		until not self:accept(",")
	end
	self:expect("]")
	return { t = actions and "action_list" or "keysyms", levels = levels }
end

-- Skips a balanced { ... } ;
function P:skip_block()
	local depth = 0
	repeat
		local k = self:next()
		if k == "{" then depth = depth + 1 elseif k == "}" then depth = depth - 1 elseif k == "eof" then
			perr(self, "unexpected end")
		end
	until depth == 0
	self:accept(";")
end

local MERGE = { include = true, augment = true, override = true, replace = true, alternate = true }

-- One declaration of a section, as { kind, ... }.
function P:decl()
	local k = self:peek()
	if MERGE[k] then
		self.i = self.i + 1
		if self:peek() == "str" then perr(self, "include statements are not supported") end
		k = self:peek()
	end
	if k == "virtual_modifiers" then
		self.i = self.i + 1
		local defs = {}
		repeat
			local name = self:fieldspec()
			local value
			if self:accept("=") then value = self:expr() end
			defs[#defs + 1] = { name = name, value = value }
		until not self:accept(",")
		self:expect(";")
		return { kind = "vmods", defs = defs }
	elseif k == "interpret" and self:peek(1) ~= "." then
		self.i = self.i + 1
		local sym = self:keysym()
		if not sym then perr(self, "expected a keysym") end
		local match
		if self:accept("+") then match = self:expr() end
		local body = self:var_block()
		return { kind = "interpret", sym = sym, match = match, body = body }
	elseif k == "type" and self:peek(1) == "str" then
		self.i = self.i + 1
		local name = self:expect("str")
		return { kind = "type", name = name, body = self:var_block() }
	elseif k == "key" and self:peek(1) == "kname" then
		self.i = self.i + 1
		local name = self:expect("kname")
		self:expect("{")
		local body = {}
		if self:peek() ~= "}" then
			repeat body[#body + 1] = self:symbols_var() until not self:accept(",")
		end
		self:expect("}")
		self:expect(";")
		return { kind = "key", name = name, body = body }
	elseif k == "modifier_map" then
		self.i = self.i + 1
		local mod = self:fieldspec()
		self:expect("{")
		local list = {}
		repeat
			if self:peek() == "kname" then
				list[#list + 1] = { key = select(2, self:next()) }
			else
				local sym = self:keysym()
				if not sym then perr(self, "expected a key or keysym") end
				list[#list + 1] = { sym = sym }
			end
		until not self:accept(",")
		self:expect("}")
		self:expect(";")
		return { kind = "modmap", mod = mod, list = list }
	elseif k == "group" and self:peek(1) ~= "." and self:peek(1) ~= "[" then
		self.i = self.i + 1
		self:expr()
		self:expect("=")
		self:expr()
		self:expect(";")
		return { kind = "ignored" }
	elseif k == "indicator" and self:peek(1) == "str" then
		self.i = self.i + 2
		self:var_block()
		return { kind = "ignored" }
	elseif (k == "indicator" and self:peek(1) ~= ".") or k == "virtual" then
		self.i = self.i + 1
		self:accept("indicator")
		self:expr()
		self:expect("=")
		self:expr()
		self:expect(";")
		return { kind = "ignored" }
	elseif k == "kname" then
		local _, name = self:next()
		self:expect("=")
		local code = self:expr()
		self:expect(";")
		return { kind = "keycode", name = name, code = code }
	elseif k == "alias" then
		self.i = self.i + 1
		local a = self:expect("kname")
		self:expect("=")
		local b = self:expect("kname")
		self:expect(";")
		return { kind = "alias", alias = a, real = b }
	elseif k == "shape" or k == "section" or k == "text" or k == "outline" or k == "solid" or k == "logo"
		or k == "overlay" or k == "row" or k == "keys" then
		self:skip_block()
		return { kind = "ignored" }
	end
	return self:var_decl()
end

-- Lhs = Expr ; | Ident ; | ! Ident ;
function P:var_decl()
	if self:accept("!") then
		local name = self:lhs()
		self:expect(";")
		return { kind = "var", lhs = name, value = { t = "bool", v = false } }
	end
	local lhs = self:lhs()
	local value = { t = "bool", v = true }
	if self:accept("=") then value = self:expr() end
	self:expect(";")
	return { kind = "var", lhs = lhs, value = value }
end

function P:var_block()
	self:expect("{")
	local body = {}
	while self:peek() ~= "}" do body[#body + 1] = self:var_decl() end
	self:expect("}")
	self:expect(";")
	return body
end

function P:symbols_var()
	if self:peek() == "[" then return { value = self:bracket_list() } end
	if self:accept("!") then return { lhs = self:lhs(), value = { t = "bool", v = false } } end
	local lhs = self:lhs()
	if self:accept("=") then
		if self:peek() == "[" then return { lhs = lhs, value = self:bracket_list() } end
		return { lhs = lhs, value = self:expr() }
	end
	return { lhs = lhs, value = { t = "bool", v = true } }
end

local SECTIONS = { xkb_keycodes = true, xkb_types = true, xkb_compatibility = true, xkb_symbols = true,
	xkb_geometry = true }
local FLAGS = { partial = true, default = true, hidden = true, alphanumeric_keys = true, modifier_keys = true,
	keypad_keys = true, function_keys = true, alternate_group = true }

function P:file()
	while FLAGS[self:peek()] do self.i = self.i + 1 end
	local k = self:next()
	if k ~= "xkb_keymap" and k ~= "xkb_semantics" and k ~= "xkb_layout" then perr(self, "expected xkb_keymap") end
	self:accept("str")
	self:expect("{")
	local sections = {}
	while self:peek() ~= "}" do
		while FLAGS[self:peek()] do self.i = self.i + 1 end
		local kind = self:next()
		if not SECTIONS[kind] then perr(self, "expected a section") end
		self:accept("str")
		if kind == "xkb_geometry" then
			self.i = self.i - 1
			if self:peek() ~= "{" then self.i = self.i + 1 end
			self:skip_block()
		else
			self:expect("{")
			local decls = {}
			while self:peek() ~= "}" do decls[#decls + 1] = self:decl() end
			self:expect("}")
			self:expect(";")
			if not sections[kind] then sections[kind] = decls end
		end
	end
	self:expect("}")
	self:accept(";")
	return sections
end

-- Expression evaluation ------------------------------------------------

local function ieq(a, b) return a:lower() == b:lower() end

-- The modifier index (0-based) named name, or nil.
local function mod_index(mods, name)
	for i, m in ipairs(mods) do
		if m.name == name then return i - 1 end
	end
	for i = 1, 8 do
		if ieq(mods[i].name, name) then return i - 1 end
	end
end

local function eval_mask(e, mods)
	local t = e.t
	if t == "int" then return e.v end
	if t == "ident" then
		local v = e.v:lower()
		if v == "all" then return REAL_ALL end
		if v == "none" then return 0 end
		local i = mod_index(mods, e.v)
		if not i then error({ xkb = "unknown modifier " .. e.v }, 0) end
		return lshift(1, i)
	end
	if t == "add" then return bor(eval_mask(e.a, mods), eval_mask(e.b, mods)) end
	if t == "sub" then return band(eval_mask(e.a, mods), bnot(eval_mask(e.b, mods))) end
	if t == "inv" then return bnot(eval_mask(e.a, mods)) end
	error({ xkb = "not a modifier mask" }, 0)
end

local function eval_int(e)
	if e.t == "int" then return e.v end
	if e.t == "neg" then return -eval_int(e.a) end
	if e.t == "pos" then return eval_int(e.a) end
	error({ xkb = "expected a number" }, 0)
end

local BOOLS = { ["true"] = true, yes = true, on = true, ["false"] = false, no = false, off = false }

local function eval_bool(e)
	if e.t == "bool" then return e.v end
	if e.t == "int" then return e.v ~= 0 end
	if e.t == "ident" then
		local v = BOOLS[e.v:lower()]
		if v ~= nil then return v end
	end
	if e.t == "not" or e.t == "inv" then return not eval_bool(e.a) end
	error({ xkb = "expected a boolean" }, 0)
end

-- A 1-based index written as N or <prefix>N (Group2, Level3).
local function eval_index(e, prefix)
	if e.t == "ident" then
		local n = e.v:lower():match("^" .. prefix .. "(%d+)$")
		if n then return tonumber(n) end
	end
	return eval_int(e)
end

-- Sections -------------------------------------------------------------

local function new_mods()
	local mods = {}
	for i, name in ipairs(REAL_NAMES) do mods[i] = { name = name, mapping = lshift(1, i - 1), real = true } end
	return mods
end

local function declare_vmods(km, decl)
	for _, d in ipairs(decl.defs) do
		local idx = mod_index(km.mods, d.name)
		local mod = idx and km.mods[idx + 1]
		if mod and mod.real then error({ xkb = "virtual modifier named like a real one: " .. d.name }, 0) end
		if not mod then
			mod = { name = d.name, mapping = 0 }
			km.mods[#km.mods + 1] = mod
		end
		if d.value then
			mod.mapping = eval_mask(d.value, km.mods)
			mod.explicit = true
		end
	end
end

local function compile_keycodes(km, decls)
	local codes, aliases = {}, {}
	for _, d in ipairs(decls) do
		if d.kind == "keycode" then
			codes[d.name] = eval_int(d.code)
		elseif d.kind == "alias" then
			aliases[d.alias] = d.real
		end
	end
	km.codes = codes
	km.aliases = aliases
end

-- The keycode of a key name, through aliases.
local function keycode(km, name)
	return km.codes[name] or (km.aliases[name] and km.codes[km.aliases[name]])
end

local function compile_types(km, decls)
	local types, by_name = {}, {}
	for _, d in ipairs(decls or {}) do
		if d.kind == "vmods" then
			declare_vmods(km, d)
		elseif d.kind == "type" then
			local ty = { name = d.name, mods = 0, levels = 1, entries = {} }
			local function entry(mods)
				for _, en in ipairs(ty.entries) do
					if en.mods == mods then return en end
				end
				local en = { mods = mods, level = 0, preserve = 0 }
				ty.entries[#ty.entries + 1] = en
				return en
			end
			for _, v in ipairs(d.body) do
				local field = v.lhs.field:lower()
				if field == "modifiers" then
					ty.mods = eval_mask(v.value, km.mods)
				end
			end
			for _, v in ipairs(d.body) do
				local field = v.lhs.field:lower()
				if field == "map" and v.lhs.index then
					local mods = band(eval_mask(v.lhs.index, km.mods), ty.mods)
					local en = entry(mods)
					en.level = eval_index(v.value, "level") - 1
					en.mapped = true
					ty.levels = math.max(ty.levels, en.level + 1)
				elseif field == "preserve" and v.lhs.index then
					local mods = band(eval_mask(v.lhs.index, km.mods), ty.mods)
					entry(mods).preserve = band(eval_mask(v.value, km.mods), mods)
				end
			end
			local mapped = {}
			for _, en in ipairs(ty.entries) do
				if en.mapped then mapped[#mapped + 1] = en end
			end
			ty.entries = mapped
			if by_name[d.name] then
				types[by_name[d.name]] = ty
			else
				types[#types + 1] = ty
				by_name[d.name] = #types
			end
		end
	end
	if #types == 0 then
		types[1] = { name = "ONE_LEVEL", mods = 0, levels = 1, entries = {} }
		by_name.ONE_LEVEL = 1
	end
	km.types, km.type_index = types, by_name
end

local MATCH_ORDER = { exactly = 1, allof = 2, noneof = 3, anyof = 4, anyofornone = 5 }

local function interp_match(e, km)
	if not e then return "anyofornone", REAL_ALL end
	if e.t == "call" then
		local pred = e.name:lower()
		if not MATCH_ORDER[pred] or #e.args ~= 1 then error({ xkb = "bad interpret predicate" }, 0) end
		return pred, eval_mask(e.args[1], km.mods)
	end
	if e.t == "ident" and e.v:lower() == "any" then return "anyof", REAL_ALL end
	return "exactly", eval_mask(e, km.mods)
end

local function set_interp_field(si, v, km)
	local field = v.lhs.field:lower()
	if field == "virtualmodifier" or field == "virtualmod" then
		local name = v.value.t == "ident" and v.value.v
		local idx = name and mod_index(km.mods, name)
		if not idx or idx < 8 then error({ xkb = "interpret virtual modifier must be virtual" }, 0) end
		si.vmod = idx
	elseif field == "repeat" then
		si.repeat_ = eval_bool(v.value)
	elseif field == "usemodmap" or field == "usemodmapmods" then
		local name = v.value.t == "ident" and v.value.v:lower()
		if name == "levelone" or name == "level1" then
			si.level_one_only = true
		elseif name == "anylevel" or name == "any" then
			si.level_one_only = false
		else
			error({ xkb = "bad useModMapMods" }, 0)
		end
	end
end

local function compile_compat(km, decls)
	local defaults, interps = {}, {}
	for _, d in ipairs(decls or {}) do
		if d.kind == "vmods" then
			declare_vmods(km, d)
		elseif d.kind == "var" and d.lhs.elem and d.lhs.elem:lower() == "interpret" then
			set_interp_field(defaults, { lhs = { field = d.lhs.field }, value = d.value }, km)
		elseif d.kind == "interpret" then
			local pred, mods = interp_match(d.match, km)
			local si = { sym = d.sym, match = pred, mods = mods, vmod = defaults.vmod, repeat_ = defaults.repeat_,
				level_one_only = defaults.level_one_only }
			for _, v in ipairs(d.body) do set_interp_field(si, v, km) end
			local replaced = false
			for i, old in ipairs(interps) do
				if old.sym == si.sym and old.mods == si.mods and old.match == si.match then
					interps[i], replaced = si, true
					break
				end
			end
			if not replaced then interps[#interps + 1] = si end
		end
	end
	-- Most specific first: interpretations of a keysym before those of any
	-- keysym, each in the order of MATCH_ORDER, then in file order.
	local sorted = {}
	for pass = 1, 2 do
		for _, pred in ipairs({ "exactly", "allof", "noneof", "anyof", "anyofornone" }) do
			for _, si in ipairs(interps) do
				if si.match == pred and ((si.sym ~= 0) == (pass == 1)) then sorted[#sorted + 1] = si end
			end
		end
	end
	km.interps = sorted
end

local REPEAT_VALUES = { ["true"] = true, yes = true, on = true, ["false"] = false, no = false, off = false }

local function key_field(km, keyi, lhs, value)
	local field = lhs.field:lower()
	local function group_of(kind)
		if lhs.index then return eval_index(lhs.index, "group") end
		for i, g in ipairs(keyi.groups) do
			if not g[kind] then return i end
		end
		return #keyi.groups + 1
	end
	local function group(n)
		for i = #keyi.groups + 1, n do keyi.groups[i] = {} end
		return keyi.groups[n]
	end
	if field == "type" then
		if value.t ~= "str" then error({ xkb = "key type must be a string" }, 0) end
		if lhs.index then
			group(eval_index(lhs.index, "group")).type = value.v
		else
			keyi.default_type = value.v
		end
	elseif field == "symbols" then
		local g = group(group_of("syms"))
		if g.syms then error({ xkb = "symbols defined twice" }, 0) end
		g.syms = value.levels or {}
	elseif field == "actions" then
		local g = group(group_of("acts"))
		g.acts = value.levels or {}
	elseif field == "vmods" or field == "virtualmods" or field == "virtualmodifiers" then
		keyi.vmodmap = eval_mask(value, km.mods)
	elseif field == "repeat" or field == "repeats" or field == "repeating" then
		local v = value.t == "bool" and value.v
		if value.t == "ident" then
			local name = value.v:lower()
			if name == "default" then v = nil else v = REPEAT_VALUES[name] end
		end
		keyi.repeat_ = v
	elseif field == "groupswrap" or field == "wrapgroups" then
		keyi.range = eval_bool(value) and "wrap" or "clamp"
	elseif field == "groupsclamp" or field == "clampgroups" then
		keyi.range = eval_bool(value) and "clamp" or "wrap"
	elseif field == "groupsredirect" or field == "redirectgroups" then
		keyi.range, keyi.redirect = "redirect", eval_index(value, "group") - 1
	end
end

local function copy_keyi(k)
	local c = {}
	for name, v in pairs(k) do c[name] = v end
	c.groups = {}
	for i, g in ipairs(k.groups) do c.groups[i] = { type = g.type, syms = g.syms, acts = g.acts } end
	return c
end

-- Number of levels of an action list, without trailing empty levels.
local function action_levels(acts)
	local n = 0
	for i, level in ipairs(acts) do
		for _, a in ipairs(level) do
			if not (a.t == "call" and a.name:lower() == "noaction") then n = i break end
		end
	end
	return n
end

local function sym_levels(syms)
	local n = 0
	for i, level in ipairs(syms) do
		if #level > 0 then n = i end
	end
	return n
end

-- First keysym of a level, or NoSymbol.
local function first_sym(level)
	return level and level[1] or 0
end

-- The type a group gets when none is given (FindAutomaticType).
local function automatic_type(levels)
	local width = #levels
	if width <= 1 then return "ONE_LEVEL" end
	local s0, s1 = first_sym(levels[1]), first_sym(levels[2])
	local alpha = keysyms.is_lower(s0) and keysyms.is_upper_or_title(s1)
	local keypad = keysyms.is_keypad(s0) or keysyms.is_keypad(s1)
	if width == 2 then
		if alpha then return "ALPHABETIC" end
		if keypad then return "KEYPAD" end
		return "TWO_LEVEL"
	end
	if width <= 4 then
		if alpha then
			local s2, s3 = first_sym(levels[3]), width == 4 and first_sym(levels[4]) or 0
			if keysyms.is_lower(s2) and keysyms.is_upper_or_title(s3) then return "FOUR_LEVEL_ALPHABETIC" end
			return "FOUR_LEVEL_SEMIALPHABETIC"
		end
		if keypad then return "FOUR_LEVEL_KEYPAD" end
		return "FOUR_LEVEL"
	end
end

local function build_key(km, keyi)
	local key = { groups = {}, range = keyi.range or "wrap", redirect = keyi.redirect or 0, modmap = 0, vmodmap = 0 }
	local count = 0
	for i, g in ipairs(keyi.groups) do
		g.width = math.max(g.syms and sym_levels(g.syms) or 0, g.acts and action_levels(g.acts) or 0)
		if g.width > 0 or keyi.default_type or g.type then count = i end
	end
	for i = 2, count do
		local g = keyi.groups[i]
		if not (g.syms or g.acts or g.type) then keyi.groups[i] = keyi.groups[1] end
	end
	for i = 1, count do
		local g = keyi.groups[i]
		local levels = {}
		for l = 1, g.width do levels[l] = g.syms and g.syms[l] or {} end
		local name = g.type or keyi.default_type or automatic_type(levels)
		local type_ = km.types[km.type_index[name] or 1]
		local out = {}
		for l = 1, type_.levels do out[l] = levels[l] or {} end
		key.groups[i] = { type = type_, levels = out, explicit_actions = g.acts ~= nil }
	end
	if keyi.vmodmap then key.vmodmap, key.explicit_vmodmap = keyi.vmodmap, true end
	if keyi.repeat_ ~= nil then key.repeats, key.explicit_repeat = keyi.repeat_, true end
	return key
end

local function compile_symbols(km, decls)
	local default = { groups = {} }
	local keyis, order = {}, {}
	local modmaps = {}
	for _, d in ipairs(decls or {}) do
		if d.kind == "vmods" then
			declare_vmods(km, d)
		elseif d.kind == "var" and d.lhs.elem and d.lhs.elem:lower() == "key" then
			key_field(km, default, { field = d.lhs.field, index = d.lhs.index }, d.value)
		elseif d.kind == "key" then
			local keyi = copy_keyi(default)
			for _, v in ipairs(d.body) do
				key_field(km, keyi, v.lhs or { field = v.value.t == "action_list" and "actions" or "symbols" }, v.value)
			end
			local code = keycode(km, d.name)
			if code then
				if not keyis[code] then order[#order + 1] = code end
				keyis[code] = keyi
			end
		elseif d.kind == "modmap" then
			modmaps[#modmaps + 1] = d
		end
	end
	local keys = {}
	for _, code in ipairs(order) do keys[code] = build_key(km, keyis[code]) end
	km.keys = keys
	local codes = {}
	for code in pairs(keys) do codes[#codes + 1] = code end
	table.sort(codes)
	km.keycodes = codes
	for _, d in ipairs(modmaps) do
		local idx
		if d.mod:lower() ~= "none" then
			idx = mod_index(km.mods, d.mod)
			if not idx or idx >= 8 then error({ xkb = "modifier_map needs a real modifier: " .. d.mod }, 0) end
		end
		for _, item in ipairs(d.list) do
			local code
			if item.key then
				code = keycode(km, item.key)
			elseif item.sym ~= 0 then
				code = km:key_for_symbol(item.sym)
			end
			if code and idx then
				keys[code] = keys[code] or { groups = {}, range = "wrap", redirect = 0, modmap = 0, vmodmap = 0 }
				keys[code].modmap = bor(keys[code].modmap, lshift(1, idx))
			end
		end
	end
end

-- The first key with sym, searching level by level of group by group
-- (FindKeyForSymbol).
function Keymap:key_for_symbol(sym)
	local group = 1
	while true do
		local any_group, level = false, 1
		while true do
			local any_level = false
			for _, code in ipairs(self.keycodes) do
				local g = self.keys[code].groups[group]
				if g and g.levels[level] then
					any_group, any_level = true, true
					for _, s in ipairs(g.levels[level]) do
						if s == sym then return code end
					end
				end
			end
			if not any_level then break end
			level = level + 1
		end
		if not any_group then return nil end
		group = group + 1
	end
end

-- Derived fields ---------------------------------------------------------

local function interp_for(km, key, syms, level)
	local found = {}
	for _, sym in ipairs(syms) do
		local pick
		for i, si in ipairs(km.interps) do
			if si.sym == sym or si.sym == 0 then
				local mods = (si.level_one_only and level ~= 1) and 0 or key.modmap
				local m, ok = si.match, false
				if m == "noneof" then
					ok = band(si.mods, mods) == 0
				elseif m == "anyofornone" then
					ok = mods == 0 or band(si.mods, mods) ~= 0
				elseif m == "anyof" then
					ok = band(si.mods, mods) ~= 0
				elseif m == "allof" then
					ok = band(si.mods, mods) == si.mods
				else
					ok = si.mods == mods
				end
				if ok then
					if i > 1 and si.sym == 0 then
						for _, prev in ipairs(found) do
							if prev == si then ok = false end
						end
						if not ok then break end
					end
					pick = si
					break
				end
			end
		end
		found[#found + 1] = pick or false
	end
	return found
end

-- Interpretations, virtual modifier mappings and type masks (ApplyInterpsToKey,
-- UpdateDerivedKeymapFields).
local function derive(km)
	for _, code in ipairs(km.keycodes) do
		local key = km.keys[code]
		local vmodmap = 0
		for gi, g in ipairs(key.groups) do
			if not g.explicit_actions then
				for li, syms in ipairs(g.levels) do
					if #syms > 0 then
						for _, si in ipairs(interp_for(km, key, syms, li)) do
							if gi == 1 and li == 1 and not key.explicit_repeat then
								if not si or si.repeat_ then key.repeats = true end
							end
							if si and si.vmod and ((gi == 1 and li == 1) or not si.level_one_only) then
								vmodmap = bor(vmodmap, lshift(1, si.vmod))
							end
						end
					end
				end
			end
		end
		if not key.explicit_vmodmap then key.vmodmap = vmodmap end
		key.repeats = key.repeats or false
	end
	for i = 9, #km.mods do
		local bitv = lshift(1, i - 1)
		for _, code in ipairs(km.keycodes) do
			local key = km.keys[code]
			if band(key.vmodmap, bitv) ~= 0 then km.mods[i].mapping = bor(km.mods[i].mapping, key.modmap) end
		end
	end
	local canonical = REAL_ALL
	for i = 9, #km.mods do canonical = bor(canonical, km.mods[i].mapping) end
	km.canonical = canonical
	for _, ty in ipairs(km.types) do
		ty.mask = km:resolve(ty.mods)
		local active = {}
		for _, en in ipairs(ty.entries) do
			if not km:unbound(en.mods) then
				en.mask, en.preserve = km:resolve(en.mods), km:resolve(en.preserve)
				active[#active + 1] = en
			end
		end
		ty.entries = active
	end
	local n = 0
	for _, code in ipairs(km.keycodes) do n = math.max(n, #km.keys[code].groups) end
	km.num_groups = n
end

-- The real (and canonical) modifiers of a mask: its real modifiers, the
-- mappings of its virtual ones, and its bits beyond the declared
-- modifiers (mod_mask_get_effective / ComputeEffectiveMask).
function Keymap:resolve(mods)
	local mask = band(mods, REAL_ALL)
	for i = 9, #self.mods do
		if band(mods, lshift(1, i - 1)) ~= 0 then mask = bor(mask, self.mods[i].mapping) end
	end
	if #self.mods < 32 then mask = bor(mask, band(mods, bnot(lshift(1, #self.mods) - 1))) end
	return mask
end

-- Whether mods names a virtual modifier mapped to nothing.
function Keymap:unbound(mods)
	for i = 9, #self.mods do
		if band(mods, lshift(1, i - 1)) ~= 0 and self.mods[i].mapping == 0 then return true end
	end
	return false
end

-- A state mask in canonical form (resolve_to_canonical_mods).
function Keymap:canonicalize(mods)
	local keep = band(mods, self.canonical)
	local rest = band(mods, bnot(self.canonical))
	local mask = 0
	for i = 9, #self.mods do
		if band(rest, lshift(1, i - 1)) ~= 0 then mask = bor(mask, self.mods[i].mapping) end
	end
	return bor(keep, mask)
end

function Keymap:effective(depressed, latched, locked)
	return bor(self:canonicalize(depressed or 0), self:canonicalize(latched or 0), self:canonicalize(locked or 0))
end

-- The effective group of a state's group in this keymap.
function Keymap:wrap_group(group)
	local n = self.num_groups
	if n == 0 then return 0 end
	return group % n
end

function Keymap:vmod_mask(name)
	for i = 9, #self.mods do
		if self.mods[i].name == name then return self.mods[i].mapping end
	end
end

-- The group a key uses for an effective group (XkbWrapGroupIntoRange); 1-based.
local function key_group(key, group)
	local n = #key.groups
	if n == 0 then return nil end
	if group >= 0 and group < n then return group + 1 end
	if key.range == "redirect" then
		return (key.redirect < n and key.redirect or 0) + 1
	elseif key.range == "clamp" then
		return group < 0 and 1 or n
	end
	return group % n + 1
end

-- The keysyms a key gives with the effective modifiers mods and the
-- effective group (xkb_state_key_get_syms, with Lock's capitalization):
-- a list (nil when none), the 0-based level and the 1-based group used.
function Keymap:lookup(code, mods, group)
	local key = self.keys[code]
	if not key then return nil end
	local gi = key_group(key, group)
	if not gi then return nil end
	local g = key.groups[gi]
	local ty = g.type
	local active = band(mods, ty.mask)
	local level, preserve = 0, 0
	for _, en in ipairs(ty.entries) do
		if en.mask == active then
			level, preserve = en.level, en.preserve
			break
		end
	end
	local syms = g.levels[level + 1]
	if not syms or #syms == 0 then return nil, level, gi end
	local consumed = band(ty.mask, bnot(preserve))
	if band(mods, LOCK) ~= 0 and band(consumed, LOCK) == 0 then
		local upper = {}
		for i, s in ipairs(syms) do upper[i] = keysyms.to_upper(s) end
		syms = upper
	end
	return syms, level, gi
end

-- Text format ------------------------------------------------------------

local function new_keymap()
	return setmetatable({ mods = new_mods(), keys = {}, keycodes = {}, types = {}, interps = {}, codes = {},
		aliases = {} }, Keymap)
end

function M.parse(text)
	local kinds, vals = lex(text)
	if not kinds then return nil, vals end
	local p = setmetatable({ kinds = kinds, vals = vals, i = 1 }, P)
	local ok, res = pcall(function()
		local sections = p:file()
		local km = new_keymap()
		compile_keycodes(km, sections.xkb_keycodes or {})
		compile_types(km, sections.xkb_types)
		compile_compat(km, sections.xkb_compatibility)
		compile_symbols(km, sections.xkb_symbols)
		derive(km)
		km.codes, km.aliases, km.interps = nil, nil, nil
		return km
	end)
	if not ok then
		if type(res) == "table" and res.xkb then return nil, "xkb keymap: " .. res.xkb end
		error(res, 0)
	end
	return res
end

return M
