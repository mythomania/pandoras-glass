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
-- The model is a Keymap, see "Model" below.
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
local utf8 = require("unicode.utf8")

local band, bor, bnot, lshift = bit.band, bit.bor, bit.bnot, bit.lshift

local M = {}

local REAL_NAMES = { "Shift", "Lock", "Control", "Mod1", "Mod2", "Mod3", "Mod4", "Mod5" }
local REAL_ALL = 0xff
local LOCK = 2
-- XKB_MAX_GROUPS of libxkbcommon.
local MAX_GROUPS = 32

-- Why the keymap being parsed can't be used, once it is known. parse tells by
-- it a bad keymap from a mistake in here.
local refused = nil
--: is(refused, Optional(String))
local function fail(message)
	refused = message
	error(message, 0)
end

-- Model ------------------------------------------------------------------

-- real: whether it is one of the eight real modifiers. A modifier's index is
-- its place in the list - 1.
--: Modifier = { name = String, mapping = Number, real = Boolean }
-- mods: the modifiers it is for, as written; mask: resolved to real ones, by
-- derive; level: from 0; preserve: those not consumed, resolved too.
--: Entry = { mods = Number, mask = Number, level = Number, preserve = Number }
--: Type = { mods = Number, mask = Number, levels = Number, entries = List(Entry) }
-- levels: the keysyms of each up to the last that has any; its type may have
-- more.
--: Group = { type = Type, levels = List(List(Number)), explicit_actions = Boolean }
-- range: "wrap", "clamp" or "redirect" to group redirect (from 0), for a group
-- the key doesn't have; modmap: real modifiers.
--: Key = { code = Number, groups = List(Group), range = String, redirect = Number, repeats = Boolean, explicit_repeat = Boolean, modmap = Number, vmodmap = Number, explicit_vmodmap = Boolean }

-- keys: by keycode. sorted: those with a definition of their own, by keycode.
-- canonical: the modifier bits a state keeps as they are.
local Keymap = {}
Keymap.__index = Keymap

-- Lexer ----------------------------------------------------------------

-- By how they are written in lower case.
local KEYWORDS = {}
for _, w in ipairs({ "xkb_keymap", "xkb_keycodes", "xkb_types", "xkb_symbols", "xkb_compatibility", "xkb_geometry",
	"xkb_semantics", "xkb_layout", "include", "override", "augment", "replace", "alternate", "virtual_modifiers",
	"type", "interpret", "action", "key", "alias", "group", "modifier_map", "indicator", "shape", "keys", "row",
	"section", "overlay", "text", "outline", "solid", "logo", "virtual", "partial", "default", "hidden",
	"alphanumeric_keys", "modifier_keys", "keypad_keys", "function_keys", "alternate_group" }) do
	KEYWORDS[w] = w
end
for _, w in ipairs({ "xkb_compatibility_map", "xkb_compat", "xkb_compat_map" }) do KEYWORDS[w] = "xkb_compatibility" end
for _, w in ipairs({ "modmap", "mod_map" }) do KEYWORDS[w] = "modifier_map" end

local ESCAPES = { n = "\n", t = "\t", r = "\r", b = "\b", f = "\f", v = "\v", e = "\27", ["\\"] = "\\", ['"'] = '"' }

local function string_literal(s)
	--: is(s, String)
	--: returns(String)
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
				local _, close = s:find("^{%x+}", i + 2)
				local cp = close and tonumber(s:sub(i + 3, close - 1), 16)
				if cp and cp > 0 and cp <= 0x10ffff then out[#out + 1] = utf8.encode_code_point(cp) end
				i = close and close + 1 or i + 2
			else
				-- Up to four octal digits, the value below 256 (scanner_oct).
				local _, last = s:find("^[0-7][0-7]?[0-7]?[0-7]?", i + 1)
				local v = last and tonumber(s:sub(i + 1, last), 8)
				if v and v > 0 and v < 256 then out[#out + 1] = string.char(v) end
				i = last and last + 1 or i + 2
			end
		end
	end
	return table.concat(out)
end

-- kinds: of each token: a punctuation character, a keyword, "str", "kname",
-- "int", "digit", "float" or "ident".
--: Tokens = { kinds = List(String), texts = List(String) }

-- The tokens of text, or nil and why it has none.
local function lex(text)
	--: is(text, String)
	local kinds, texts, n = {}, {}, 0
	local pos, len = 1, #text
	local find, sub, byte = string.find, string.sub, string.byte
	while true do
		local _, blank = find(text, "^[ \t\r\n\f\v]+", pos)
		if blank then pos = blank + 1 end
		if pos > len then return { kinds = kinds, texts = texts } end
		local c = byte(text, pos)
		if c == 35 or (c == 47 and byte(text, pos + 1) == 47) then -- # or //
			pos = (find(text, "\n", pos, true) or len) + 1
		elseif sub(text, pos, pos + 2) == "\226\128\142" or sub(text, pos, pos + 2) == "\226\128\143" then
			pos = pos + 3 -- U+200E, U+200F
		elseif c == 34 then -- "
			local quote = nil
			local from = pos + 1
			while not quote do
				local q = find(text, '[\\"\n]', from)
				if not q or byte(text, q) == 10 then return nil, "unterminated string literal" end
				if byte(text, q) == 34 then quote = q end
				from = q + 2
			end
			n = n + 1
			kinds[n], texts[n] = "str", string_literal(sub(text, pos + 1, quote - 1))
			pos = quote + 1
		elseif c == 60 then -- <
			local _, close = find(text, "^[!-=?-~]*>", pos + 1)
			if not close then return nil, "unterminated key name literal" end
			n = n + 1
			kinds[n], texts[n] = "kname", sub(text, pos + 1, close - 1)
			pos = close + 1
		else
			local kind = nil
			local _, last = find(text, "^[A-Za-z_][A-Za-z0-9_]*", pos)
			if last then
				kind = KEYWORDS[sub(text, pos, last):lower()] or "ident"
			else
				_, last = find(text, "^0[xX]%x+", pos)
				if not last then _, last = find(text, "^%d+%.?%d*", pos) end
				if last then
					kind = last == pos and "digit" or find(sub(text, pos, last), ".", 1, true) and "float" or "int"
				elseif find(text, "^[;{}=%[%]().,+%-*/!~]", pos) then
					kind, last = sub(text, pos, pos), pos
				end
			end
			if not (kind and last) then return nil, "unrecognized token at byte " .. pos end
			n = n + 1
			kinds[n], texts[n] = kind, sub(text, pos, last)
			pos = last + 1
		end
	end
end

-- Parser ---------------------------------------------------------------

-- What a key does or types at one level. acts: whether it has an action
-- other than NoAction.
--: Level = { syms = List(Number), acts = Boolean }
-- field: the one it is for when none is named, "symbols" or "actions".
--: Levels = { field = String, list = List(Level) }
--: Call = { name = String, args = List(Expr) }
--: Pair = { a = Expr, b = Expr }
-- One of them; word: an identifier; refers: whether it is a name with an
-- element or an index; positive: +x; negative: -x; negated: !x; inverted: ~x.
-- None for what nothing takes.
--: Expr = { number = Optional(Number), truth = Optional(Boolean), str = Optional(String), word = Optional(String), refers = Optional(Boolean), call = Optional(Call), sum = Optional(Pair), difference = Optional(Pair), positive = Optional(Expr), negative = Optional(Expr), negated = Optional(Expr), inverted = Optional(Expr), levels = Optional(Levels) }
-- elem.field[index] = value; field and elem in lower case.
--: Var = { field = String, elem = Optional(String), index = Optional(Expr), value = Expr }
--: ModifierDecl = { name = String, value = Optional(Expr) }
--: InterpretDecl = { sym = Number, match = Optional(Expr), body = List(Var) }
--: Named = { name = String, body = List(Var) }
-- Of a real modifier: names of keys, or keysyms.
--: Mapped = { name = Optional(String), sym = Number }
--: ModmapDecl = { mod = String, keys = List(Mapped) }
--: KeycodeDecl = { name = String, code = Expr }
--: AliasDecl = { name = String, real = String }
-- One of them, or none for a declaration without effect.
--: Decl = { modifiers = Optional(List(ModifierDecl)), interpret = Optional(InterpretDecl), type = Optional(Named), key = Optional(Named), modmap = Optional(ModmapDecl), keycode = Optional(KeycodeDecl), alias = Optional(AliasDecl), var = Optional(Var) }

local P = {}
P.__index = P

-- The kinds of the next token and of the one after it.
function P:peek() return self.kinds[self.i] or "eof" end
function P:after() return self.kinds[self.i + 1] or "eof" end
function P:text() return self.texts[self.i] or "eof" end
function P:fail(message) fail(message .. " (token " .. self.i .. ": " .. self:text() .. ")") end
function P:next()
	local kind = self:peek()
	self.i = self.i + 1
	return kind
end
function P:take()
	local text = self:text()
	self.i = self.i + 1
	return text
end
function P:is(kind) return self:peek() == kind end
function P:accept(kind)
	if not self:is(kind) then return false end
	self.i = self.i + 1
	return true
end
-- The text of the token.
function P:expect(kind)
	if not self:is(kind) then self:fail("expected " .. kind) end
	return self:take()
end

-- FieldSpec: an identifier or one of the keywords that name elements.
local ELEMENTS = { action = true, interpret = true, type = true, key = true, group = true, modifier_map = true,
	indicator = true, shape = true, row = true, section = true, text = true, default = true }

function P:fieldspec()
	local k = self:peek()
	if k ~= "ident" and not ELEMENTS[k] then self:fail("expected a name") end
	return self:take()
end

-- The element, or nil, the field and the index, or nil.
function P:reference()
	--: returns(Optional(String), String, Optional(Expr))
	local elem, field, index = nil, self:fieldspec(), nil
	if self:accept(".") then elem, field = field, self:fieldspec() end
	if self:accept("[") then
		index = self:expr()
		self:expect("]")
	end
	return elem, field, index
end

function P:exprlist(close)
	--: is(close, String)
	--: returns(List(Expr))
	local list = {}
	if self:is(close) then return list end
	repeat list[#list + 1] = self:expr() until not self:accept(",")
	return list
end

function P:term()
	--: returns(Expr)
	local k, text = self:peek(), self:text()
	if self:accept("-") then
		return { negative = self:term() }
	elseif self:accept("+") then
		return { positive = self:term() }
	elseif self:accept("!") then
		return { negated = self:term() }
	elseif self:accept("~") then
		return { inverted = self:term() }
	elseif k == "(" then
		self.i = self.i + 1
		local e = self:expr()
		self:expect(")")
		return e
	elseif k == "{" then
		self.i = self.i + 1
		self:exprlist("}")
		self:expect("}")
		return {}
	elseif k == "int" or k == "digit" then
		self.i = self.i + 1
		return { number = tonumber(text) }
	elseif k == "float" or k == "kname" then
		self.i = self.i + 1
		return {}
	elseif k == "str" then
		self.i = self.i + 1
		return { str = text }
	elseif (k == "ident" or ELEMENTS[k]) and self:after() == "(" then
		self.i = self.i + 2
		local args = self:exprlist(")")
		self:expect(")")
		return { call = { name = text, args = args } }
	end
	local elem, field, index = self:reference()
	if elem or index then return { refers = true } end
	return { word = field }
end

local PRECEDENCE = { ["+"] = 1, ["-"] = 1, ["*"] = 2, ["/"] = 2 }

function P:binary(min)
	--: is(min, Number)
	--: returns(Expr)
	local a = self:term()
	--: is(a, Expr)
	while true do
		local k = self:peek()
		local precedence = PRECEDENCE[k]
		if not precedence or precedence < min then return a end
		self.i = self.i + 1
		local pair = { a = a, b = self:binary(precedence + 1) }
		--: is(pair, Pair)
		a = { sum = k == "+" and pair or nil, difference = k == "-" and pair or nil }
	end
end

function P:expr()
	--: returns(Expr)
	local e = self:binary(1)
	if (e.word or e.refers) and self:accept("=") then
		self:expr()
		return {}
	end
	return e
end

-- A keysym literal (KeySymLit or STRING), or nil when the next token is not one.
function P:keysym()
	local k = self:peek()
	if k ~= "section" and k ~= "digit" and k ~= "int" and k ~= "str" and (k ~= "ident" or self:after() == "(") then
		return nil
	end
	local text = self:take()
	if k == "section" then return 0xa7 end
	if k == "digit" then return text:byte() end
	if k == "int" then
		local sym = tonumber(text)
		return sym and sym <= 0x1fffffff and sym or 0
	end
	if k == "ident" then
		local name = text:lower()
		if name == "any" or name == "nosymbol" then return 0 end
		if name == "none" or name == "voidsymbol" then return 0xffffff end
		return keysyms.keysym_from_name(text) or 0
	end
	local characters = {}
	for c in text:gmatch("[%z\1-\127\194-\244][\128-\191]*") do characters[#characters + 1] = c end
	local character = characters[1]
	if not character or characters[2] then return 0 end
	local n, value = #character, 0
	for j, b in ipairs({ character:byte(1, -1) }) do
		if j > 1 then
			value = value * 64 + band(b, 0x3f)
		else
			value = n == 1 and b or band(b, lshift(1, 7 - n) - 1)
		end
	end
	return keysyms.keysym_from_code_point(value) or 0
end

-- Adds a keysym, a string or an action to level. Returns whether it was an
-- action.
function P:level_part(level)
	--: is(level, Level)
	--: returns(Boolean)
	local sym = self:keysym()
	if sym then
		if sym ~= 0 then level.syms[#level.syms + 1] = sym end
		return false
	end
	local action = self:term()
	if not action.call or action.call.name:lower() ~= "noaction" then level.acts = true end
	return true
end

-- [ level, level... ] where a level is a keysym, a string, { keysyms },
-- an action, { actions } or {}.
function P:bracket_list()
	--: returns(Levels)
	self:expect("[")
	local levels, actions = {}, false
	--: is(levels, List(Level))
	if not self:is("]") then
		repeat
			local level = { syms = {}, acts = false }
			--: is(level, Level)
			if not self:accept("{") then
				actions = self:level_part(level) or actions
			elseif not self:accept("}") then
				repeat actions = self:level_part(level) or actions until not self:accept(",")
				self:expect("}")
			end
			levels[#levels + 1] = level
		until not self:accept(",")
	end
	self:expect("]")
	return { field = actions and "actions" or "symbols", list = levels }
end

-- Skips a balanced { ... } ;
function P:skip_block()
	local depth = 0
	repeat
		local k = self:next()
		if k == "{" then depth = depth + 1 elseif k == "}" then depth = depth - 1 elseif k == "eof" then
			self:fail("unexpected end")
		end
	until depth == 0
	self:accept(";")
end

-- Skips name = value ;
function P:skip_assignment()
	self:expr()
	self:expect("=")
	self:expr()
	self:expect(";")
end

local MERGE = { include = true, augment = true, override = true, replace = true, alternate = true }
local WITHOUT_EFFECT = { shape = true, section = true, text = true, outline = true, solid = true, logo = true,
	overlay = true, row = true, keys = true }

-- One declaration of a section.
function P:decl()
	--: returns(Decl)
	if MERGE[self:peek()] then
		self.i = self.i + 1
		if self:is("str") then self:fail("include statements are not supported") end
	end
	local k, after = self:peek(), self:after()
	if k == "virtual_modifiers" then
		self.i = self.i + 1
		local modifiers = {}
		--: is(modifiers, List(ModifierDecl))
		repeat
			modifiers[#modifiers + 1] = { name = self:fieldspec(), value = self:accept("=") and self:expr() or nil }
		until not self:accept(",")
		self:expect(";")
		return { modifiers = modifiers }
	elseif k == "interpret" and after ~= "." then
		self.i = self.i + 1
		local sym = self:keysym()
		if not sym then self:fail("expected a keysym") end
		local match = self:accept("+") and self:expr() or nil
		return { interpret = { sym = sym, match = match, body = self:var_block() } }
	elseif k == "type" and after == "str" then
		self.i = self.i + 1
		return { type = { name = self:expect("str"), body = self:var_block() } }
	elseif k == "key" and after == "kname" then
		self.i = self.i + 1
		local name = self:expect("kname")
		self:expect("{")
		local body = {}
		if not self:is("}") then
			repeat body[#body + 1] = self:symbols_var() until not self:accept(",")
		end
		self:expect("}")
		self:expect(";")
		return { key = { name = name, body = body } }
	elseif k == "modifier_map" then
		self.i = self.i + 1
		local mod = self:fieldspec()
		self:expect("{")
		local keys = {}
		--: is(keys, List(Mapped))
		repeat
			if self:is("kname") then
				keys[#keys + 1] = { name = self:take(), sym = 0 }
			else
				local sym = self:keysym()
				if not sym then self:fail("expected a key or keysym") end
				keys[#keys + 1] = { name = nil, sym = sym }
			end
		until not self:accept(",")
		self:expect("}")
		self:expect(";")
		return { modmap = { mod = mod, keys = keys } }
	elseif k == "group" and after ~= "." and after ~= "[" then
		self.i = self.i + 1
		self:skip_assignment()
		return {}
	elseif k == "indicator" and after == "str" then
		self.i = self.i + 2
		self:var_block()
		return {}
	elseif (k == "indicator" and after ~= ".") or k == "virtual" then
		self.i = self.i + 1
		self:accept("indicator")
		self:skip_assignment()
		return {}
	elseif k == "kname" then
		local name = self:take()
		self:expect("=")
		local code = self:expr()
		self:expect(";")
		return { keycode = { name = name, code = code } }
	elseif k == "alias" then
		self.i = self.i + 1
		local name = self:expect("kname")
		self:expect("=")
		local real = self:expect("kname")
		self:expect(";")
		return { alias = { name = name, real = real } }
	elseif WITHOUT_EFFECT[k] then
		self:skip_block()
		return {}
	end
	return { var = self:var_decl() }
end

-- What a Var says.
function P:var(value)
	--: is(value, Optional(Expr))
	--: returns(Var)
	local elem, field, index = self:reference()
	return { elem = elem and elem:lower(), field = field:lower(), index = index, value = value or { truth = true } }
end

-- Lhs = Expr ; | Ident ; | ! Ident ;
function P:var_decl()
	if self:accept("!") then
		local var = self:var({ truth = false })
		self:expect(";")
		return var
	end
	local var = self:var()
	if self:accept("=") then var.value = self:expr() end
	self:expect(";")
	return var
end

function P:var_block()
	self:expect("{")
	local body = {}
	while not self:is("}") do body[#body + 1] = self:var_decl() end
	self:expect("}")
	self:expect(";")
	return body
end

function P:symbols_var()
	--: returns(Var)
	if self:is("[") then
		local value = self:bracket_list()
		return { elem = nil, field = value.field, index = nil, value = { levels = value } }
	end
	if self:accept("!") then return self:var({ truth = false }) end
	local var = self:var()
	if self:accept("=") then
		var.value = self:is("[") and { levels = self:bracket_list() } or self:expr()
	end
	return var
end

local SECTIONS = { xkb_keycodes = true, xkb_types = true, xkb_compatibility = true, xkb_symbols = true,
	xkb_geometry = true }
local FLAGS = { partial = true, default = true, hidden = true, alphanumeric_keys = true, modifier_keys = true,
	keypad_keys = true, function_keys = true, alternate_group = true }

-- The declarations of each section.
function P:file()
	while FLAGS[self:peek()] do self.i = self.i + 1 end
	local k = self:next()
	if k ~= "xkb_keymap" and k ~= "xkb_semantics" and k ~= "xkb_layout" then self:fail("expected xkb_keymap") end
	self:accept("str")
	self:expect("{")
	local sections = {}
	--: is(sections, Map(String, List(Decl)))
	while not self:is("}") do
		while FLAGS[self:peek()] do self.i = self.i + 1 end
		local kind = self:next()
		if not SECTIONS[kind] then self:fail("expected a section") end
		self:accept("str")
		if kind == "xkb_geometry" then
			self:skip_block()
		else
			self:expect("{")
			local decls = {}
			while not self:is("}") do decls[#decls + 1] = self:decl() end
			self:expect("}")
			self:expect(";")
			sections[kind] = sections[kind] or decls
		end
	end
	self:expect("}")
	self:accept(";")
	return sections
end

-- Expression evaluation ------------------------------------------------

-- The modifier index (0-based) named name, or nil.
local function mod_index(mods, name)
	--: is(mods, List(Modifier))
	--: is(name, String)
	--: returns(Optional(Number))
	for i, m in ipairs(mods) do
		if m.name == name then return i - 1 end
	end
	for i, m in ipairs(mods) do
		if m.real and m.name:lower() == name:lower() then return i - 1 end
	end
	return nil
end

local function eval_mask(e, mods)
	--: is(e, Expr)
	--: returns(Number)
	if e.number then return e.number end
	local name = e.word
	if name then
		if name:lower() == "all" then return REAL_ALL end
		if name:lower() == "none" then return 0 end
		local i = mod_index(mods, name)
		if not i then fail("unknown modifier " .. name) end
		return lshift(1, i)
	end
	local sum, difference = e.sum, e.difference
	if sum then return bor(eval_mask(sum.a, mods), eval_mask(sum.b, mods)) end
	if difference then return band(eval_mask(difference.a, mods), bnot(eval_mask(difference.b, mods))) end
	if e.inverted then return bnot(eval_mask(e.inverted, mods)) end
	fail("not a modifier mask")
end

local function eval_int(e)
	--: is(e, Expr)
	if e.number then return e.number end
	if e.negative then return -eval_int(e.negative) end
	if e.positive then return eval_int(e.positive) end
	fail("expected a number")
end

local BOOLS = { ["true"] = true, yes = true, on = true, ["false"] = false, no = false, off = false }

local function eval_bool(e)
	--: is(e, Expr)
	--: returns(Boolean)
	local known = e.truth
	if e.word then known = BOOLS[e.word:lower()] end
	if known ~= nil then return known end
	if e.number then return e.number ~= 0 end
	local denied = e.negated or e.inverted
	if denied then return not eval_bool(denied) end
	fail("expected a boolean")
end

-- A 1-based index written as N or <prefix>N (Group2, Level3).
local function eval_index(e, prefix)
	--: is(e, Expr)
	--: returns(Number)
	local digits = e.word and e.word:lower():match("^" .. prefix .. "(%d+)$")
	return digits and tonumber(digits) or eval_int(e)
end

-- Sections -------------------------------------------------------------

local function new_mods()
	local mods = {}
	--: is(mods, List(Modifier))
	for i, name in ipairs(REAL_NAMES) do mods[i] = { name = name, mapping = lshift(1, i - 1), real = true } end
	return mods
end

local function declare_modifiers(mods, decls)
	--: is(mods, List(Modifier))
	--: is(decls, List(ModifierDecl))
	--: returns()
	for _, d in ipairs(decls) do
		local index = mod_index(mods, d.name)
		local mod = index and mods[index + 1]
		if mod and mod.real then fail("virtual modifier named like a real one: " .. d.name) end
		if not mod then
			local new = { name = d.name, mapping = 0, real = false }
			--: is(new, Modifier)
			local place = #mods + 1
			mods[place] = new
			mod = mods[place]
		end
		if d.value then mod.mapping = eval_mask(d.value, mods) end
	end
end

-- Keycodes by name.
local function compile_keycodes(decls)
	--: is(decls, List(Decl))
	--: returns(Map(String, Number))
	local codes, real_codes = {}, {}
	for _, d in ipairs(decls) do
		if d.keycode then real_codes[d.keycode.name] = eval_int(d.keycode.code) end
	end
	for _, d in ipairs(decls) do
		if d.alias then codes[d.alias.name] = real_codes[d.alias.real] end
	end
	for name, code in pairs(real_codes) do codes[name] = code end
	return codes
end

-- What the map and preserve fields of a type say, in the order that they
-- mention modifiers in, and the number of levels.
local function type_entries(body, declared, mods)
	--: is(body, List(Var))
	--: returns(List(Entry), Number)
	local levels, preserved, order, count = {}, {}, {}, 1
	for _, v in ipairs(body) do
		if v.index and (v.field == "map" or v.field == "preserve") then
			local mask = band(eval_mask(v.index, mods), declared)
			if not levels[mask] and not preserved[mask] then order[#order + 1] = mask end
			if v.field == "map" then
				local level = eval_index(v.value, "level")
				levels[mask] = level - 1
				count = math.max(count, level)
			else
				preserved[mask] = band(eval_mask(v.value, mods), mask)
			end
		end
	end
	local entries = {}
	--: is(entries, List(Entry))
	for _, mask in ipairs(order) do
		local level = levels[mask]
		if level then
			entries[#entries + 1] = { mods = mask, mask = 0, level = level, preserve = preserved[mask] or 0 }
		end
	end
	return entries, count
end

-- default: the type of a group whose own isn't there.
--: Types = { list = List(Type), by_name = Map(String, Type), default = Type }

local function compile_types(mods, decls)
	--: is(decls, List(Decl))
	--: is(mods, List(Modifier))
	--: returns(Types)
	local list, by_name = {}, {}
	--: is(list, List(Type))
	--: is(by_name, Map(String, Type))
	for _, d in ipairs(decls) do
		local type_ = d.type
		if d.modifiers then
			declare_modifiers(mods, d.modifiers)
		elseif type_ then
			local declared = 0
			for _, v in ipairs(type_.body) do
				if v.field == "modifiers" then declared = eval_mask(v.value, mods) end
			end
			local known = by_name[type_.name]
			--: is(known, Optional(Type))
			local ty = known or { mods = 0, mask = 0, levels = 1, entries = {} }
			--: is(ty, Type)
			ty.mods = declared
			ty.entries, ty.levels = type_entries(type_.body, declared, mods)
			if not known then list[#list + 1], by_name[type_.name] = ty, ty end
		end
	end
	local default = list[1] or { mods = 0, mask = 0, levels = 1, entries = {} }
	--: is(default, Type)
	if #list == 0 then
		list[1] = default
		by_name.ONE_LEVEL = default
	end
	return { list = list, by_name = by_name, default = default }
end

-- What a keysym does to the key that gives it. sym: 0 for any; match: how
-- mods and the key's modifiers have to match, one of MATCH_ORDER; vmod: the
-- index of the virtual modifier it gives the key.
--: Interpret = { sym = Number, match = String, mods = Number, vmod = Optional(Number), repeats = Boolean, level_one_only = Boolean }

-- Most specific first.
local MATCH_ORDER = { "exactly", "allof", "noneof", "anyof", "anyofornone" }

local function interpret_match(e, mods)
	--: is(e, Optional(Expr))
	if not e then return "anyofornone", REAL_ALL end
	local call = e.call
	if call then
		local mask = call.args[1]
		for _, match in ipairs(MATCH_ORDER) do
			if match == call.name:lower() and mask and not call.args[2] then return match, eval_mask(mask, mods) end
		end
		fail("bad interpret predicate")
	end
	if e.word and e.word:lower() == "any" then return "anyof", REAL_ALL end
	return "exactly", eval_mask(e, mods)
end

local function set_interpret_field(si, v, mods)
	--: is(si, Interpret)
	--: is(v, Var)
	--: returns()
	local field, name = v.field, v.value.word
	if field == "virtualmodifier" or field == "virtualmod" then
		local index = name and mod_index(mods, name)
		if not index or index < 8 then fail("interpret virtual modifier must be virtual") end
		si.vmod = index
	elseif field == "repeat" then
		si.repeats = eval_bool(v.value)
	elseif field == "usemodmap" or field == "usemodmapmods" then
		local levels = name and name:lower()
		if levels == "levelone" or levels == "level1" then
			si.level_one_only = true
		elseif levels == "anylevel" or levels == "any" then
			si.level_one_only = false
		else
			fail("bad useModMapMods")
		end
	end
end

-- The interpretations, the most specific first: those of a keysym before
-- those of any keysym, each in the order of MATCH_ORDER, then in file order.
local function compile_compat(mods, decls)
	--: is(decls, List(Decl))
	--: is(mods, List(Modifier))
	--: returns(List(Interpret))
	local defaults, interprets = { sym = 0, match = "", mods = 0, vmod = nil, repeats = false, level_one_only = false }, {}
	--: is(defaults, Interpret)
	--: is(interprets, List(Interpret))
	for _, d in ipairs(decls) do
		local decl = d.interpret
		if d.modifiers then
			declare_modifiers(mods, d.modifiers)
		elseif d.var and d.var.elem == "interpret" then
			set_interpret_field(defaults, d.var, mods)
		elseif decl then
			local match, mask = interpret_match(decl.match, mods)
			local si = { sym = decl.sym, match = match, mods = mask, vmod = defaults.vmod, repeats = defaults.repeats,
				level_one_only = defaults.level_one_only }
			--: is(si, Interpret)
			for _, v in ipairs(decl.body) do set_interpret_field(si, v, mods) end
			local at = #interprets + 1
			for i, old in ipairs(interprets) do
				if old.sym == si.sym and old.mods == si.mods and old.match == si.match then at = i end
			end
			interprets[at] = si
		end
	end
	local sorted = {}
	for _, of_any in ipairs({ false, true }) do
		for _, match in ipairs(MATCH_ORDER) do
			for _, si in ipairs(interprets) do
				if si.match == match and (si.sym == 0) == of_any then sorted[#sorted + 1] = si end
			end
		end
	end
	return sorted
end

-- A group and a key as symbols sections define them.
--: GroupInfo = { type = Optional(String), syms = Optional(List(Level)), acts = Optional(List(Level)) }
--: KeyInfo = { groups = List(GroupInfo), default_type = Optional(String), vmodmap = Optional(Number), repeats = Optional(Boolean), range = String, redirect = Number }

local function set_key_field(info, v, mods)
	--: is(info, KeyInfo)
	--: is(v, Var)
	--: returns()
	local field, value = v.field, v.value
	-- The group that v names, or the first without this kind of thing.
	local function group(has)
		--: is(has, Function({ GroupInfo }, { Boolean }))
		--: returns(GroupInfo)
		local groups, n = info.groups, 1
		if v.index then
			n = eval_index(v.index, "group")
		else
			for i, g in ipairs(groups) do
				if n == i and has(g) then n = i + 1 end
			end
		end
		if n < 1 or n > MAX_GROUPS then fail("no group " .. n) end
		for i = #groups + 1, n do groups[i] = { type = nil, syms = nil, acts = nil } end
		return groups[n] or fail("no group " .. n)
	end
	if field == "type" then
		if not value.str then fail("key type must be a string") end
		if v.index then
			group(function() return false end).type = value.str
		else
			info.default_type = value.str
		end
	elseif field == "symbols" then
		local g = group(function(g) return g.syms ~= nil end)
		if g.syms then fail("symbols defined twice") end
		g.syms = value.levels and value.levels.list or {}
	elseif field == "actions" then
		group(function(g) return g.acts ~= nil end).acts = value.levels and value.levels.list or {}
	elseif field == "vmods" or field == "virtualmods" or field == "virtualmodifiers" then
		info.vmodmap = eval_mask(value, mods)
	elseif field == "repeat" or field == "repeats" or field == "repeating" then
		if value.word then
			info.repeats = BOOLS[value.word:lower()] -- "default" isn't there
		else
			info.repeats = value.truth or false
		end
	elseif field == "groupswrap" or field == "wrapgroups" then
		info.range = eval_bool(value) and "wrap" or "clamp"
	elseif field == "groupsclamp" or field == "clampgroups" then
		info.range = eval_bool(value) and "clamp" or "wrap"
	elseif field == "groupsredirect" or field == "redirectgroups" then
		info.range, info.redirect = "redirect", eval_index(value, "group") - 1
	end
end

local function copy_info(info)
	--: is(info, KeyInfo)
	--: returns(KeyInfo)
	local groups = {}
	--: is(groups, List(GroupInfo))
	for i, g in ipairs(info.groups) do groups[i] = { type = g.type, syms = g.syms, acts = g.acts } end
	return { groups = groups, default_type = info.default_type, vmodmap = info.vmodmap, repeats = info.repeats,
		range = info.range, redirect = info.redirect }
end

-- Number of levels of a group, without trailing empty ones.
local function width(g)
	--: is(g, GroupInfo)
	--: returns(Number)
	local n = 0
	for i, level in ipairs(g.syms or {}) do
		if #level.syms > 0 then n = i end
	end
	for i, level in ipairs(g.acts or {}) do
		if level.acts then n = math.max(n, i) end
	end
	return n
end

-- The type a group with these levels gets when none is given
-- (FindAutomaticType), or nil.
local function automatic_type(levels)
	--: is(levels, List(List(Number)))
	-- First keysym of a level, or NoSymbol.
	local function sym(level) return levels[level] and levels[level][1] or 0 end
	if #levels <= 1 then return "ONE_LEVEL" end
	local alpha = keysyms.is_lowercase(sym(1)) and keysyms.is_uppercase_or_titlecase(sym(2))
	local keypad = keysyms.is_keypad(sym(1)) or keysyms.is_keypad(sym(2))
	if #levels == 2 then return alpha and "ALPHABETIC" or keypad and "KEYPAD" or "TWO_LEVEL" end
	if #levels > 4 then return nil end
	if alpha then
		return keysyms.is_lowercase(sym(3)) and keysyms.is_uppercase_or_titlecase(sym(4)) and "FOUR_LEVEL_ALPHABETIC"
			or "FOUR_LEVEL_SEMIALPHABETIC"
	end
	return keypad and "FOUR_LEVEL_KEYPAD" or "FOUR_LEVEL"
end

local function build_group(g, default_type, types)
	--: is(g, GroupInfo)
	--: is(types, Types)
	--: is(default_type, Optional(String))
	--: returns(Group)
	local given = {}
	for l = 1, width(g) do
		local level = g.syms and g.syms[l]
		given[l] = level and level.syms or {}
	end
	local name = g.type or default_type or automatic_type(given)
	local ty = name and types.by_name[name] or types.default
	local levels = {}
	for l = 1, math.min(ty.levels, #given) do levels[l] = given[l] end
	return { type = ty, levels = levels, explicit_actions = g.acts ~= nil }
end

local function build_key(code, info, types)
	--: is(info, KeyInfo)
	--: returns(Key)
	-- Up to the last group that has something, those without anything are
	-- like the first.
	local count = 0
	for i, g in ipairs(info.groups) do
		if width(g) > 0 or info.default_type or g.type then count = i end
	end
	local groups, first = {}, info.groups[1]
	--: is(groups, List(Group))
	for i, g in ipairs(info.groups) do
		local is_empty = not (g.syms or g.acts or g.type)
		if i <= count then groups[i] = build_group(is_empty and first or g, info.default_type, types) end
	end
	return { code = code, groups = groups, range = info.range, redirect = info.redirect,
		repeats = info.repeats or false, explicit_repeat = info.repeats ~= nil,
		modmap = 0, vmodmap = info.vmodmap or 0, explicit_vmodmap = info.vmodmap ~= nil }
end

-- The keys by keycode, and those with a definition in order of keycodes.
local function compile_symbols(mods, codes, types, decls)
	--: is(codes, Map(String, Number))
	--: is(decls, List(Decl))
	--: returns(Map(Number, Key), List(Key))
	local default = { groups = {}, default_type = nil, vmodmap = nil, repeats = nil, range = "wrap", redirect = 0 }
	--: is(default, KeyInfo)
	local infos = {}
	--: is(infos, Map(Number, KeyInfo))
	for _, d in ipairs(decls) do
		local decl = d.key
		if d.modifiers then
			declare_modifiers(mods, d.modifiers)
		elseif d.var and d.var.elem == "key" then
			set_key_field(default, d.var, mods)
		elseif decl then
			local info = copy_info(default)
			--: is(info, KeyInfo)
			for _, v in ipairs(decl.body) do set_key_field(info, v, mods) end
			local code = codes[decl.name]
			if code then infos[code] = info end
		end
	end
	local keys, sorted = {}, {}
	--: is(keys, Map(Number, Key))
	--: is(sorted, List(Key))
	for code, info in pairs(infos) do
		local key = build_key(code, info, types)
		--: is(key, Key)
		keys[code] = key
		sorted[#sorted + 1] = key
	end
	table.sort(sorted, function(a, b) return a.code < b.code end)
	return keys, sorted
end

-- Gives keys the real modifiers that modifier_map says.
local function map_modifiers(km, codes, decls)
	--: is(km, Keymap)
	--: is(codes, Map(String, Number))
	--: is(decls, List(Decl))
	--: returns()
	for _, d in ipairs(decls) do
		local map = d.modmap
		if map and map.mod:lower() ~= "none" then
			local index = mod_index(km.mods, map.mod)
			if not index or index >= 8 then fail("modifier_map needs a real modifier: " .. map.mod) end
			for _, item in ipairs(map.keys) do
				local code = nil
				if item.name then
					code = codes[item.name]
				elseif item.sym ~= 0 then
					code = km:key_for_symbol(item.sym)
				end
				if code then
					local key = km.keys_by_keycode[code] or { code = code, groups = {}, range = "wrap", redirect = 0, repeats = false,
						explicit_repeat = false, modmap = 0, vmodmap = 0, explicit_vmodmap = false }
					--: is(key, Key)
					key.modmap = bor(key.modmap, lshift(1, index))
					km.keys_by_keycode[code] = key
				end
			end
		end
	end
end

-- The first key with sym, searching level by level of group by group
-- (FindKeyForSymbol), or nil.
function Keymap:key_for_symbol(sym)
	local group = 1
	while true do
		local any_group, level = false, 1
		while true do
			local any_level = false
			for _, key in ipairs(self.sorted) do
				local g = key.groups[group]
				if g then any_group = true end
				local syms = g and g.levels[level]
				if syms then
					any_level = true
					for _, s in ipairs(syms) do
						if s == sym then return key.code end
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

local function matches(si, mods)
	--: is(si, Interpret)
	--: returns(Boolean)
	if si.match == "noneof" then return band(si.mods, mods) == 0 end
	if si.match == "anyofornone" then return mods == 0 or band(si.mods, mods) ~= 0 end
	if si.match == "anyof" then return band(si.mods, mods) ~= 0 end
	if si.match == "allof" then return band(si.mods, mods) == si.mods end
	return si.mods == mods
end

-- The interpretation of a keysym at a level of a key with these modifiers,
-- or nil. found: those of the level's keysyms before it; one of any keysym
-- applies once.
local function interpret(interprets, sym, level, modmap, found)
	--: is(interprets, List(Interpret))
	--: is(found, List(Interpret))
	--: returns(Optional(Interpret))
	for i, si in ipairs(interprets) do
		if (si.sym == sym or si.sym == 0) and matches(si, si.level_one_only and level ~= 1 and 0 or modmap) then
			if i > 1 and si.sym == 0 then
				for _, previous in ipairs(found) do
					if previous == si then return nil end
				end
			end
			return si
		end
	end
	return nil
end

-- What the interpretations of its keysyms make of a key (ApplyInterpsToKey).
local function apply_interprets(key, interprets)
	--: is(key, Key)
	--: returns()
	local vmodmap = 0
	for gi, g in ipairs(key.groups) do
		for li, syms in ipairs(g.explicit_actions and {} or g.levels) do
			local is_first = gi == 1 and li == 1
			local found = {}
			for _, sym in ipairs(syms) do
				local si = interpret(interprets, sym, li, key.modmap, found)
				if si then found[#found + 1] = si end
				if is_first and not key.explicit_repeat and (not si or si.repeats) then key.repeats = true end
				if si and si.vmod and (is_first or not si.level_one_only) then
					vmodmap = bor(vmodmap, lshift(1, si.vmod))
				end
			end
		end
	end
	if not key.explicit_vmodmap then key.vmodmap = vmodmap end
end

-- Interpretations, virtual modifier mappings and type masks
-- (UpdateDerivedKeymapFields).
local function derive(km, interprets, types)
	--: is(km, Keymap)
	--: is(types, List(Type))
	--: returns()
	for _, key in ipairs(km.sorted) do apply_interprets(key, interprets) end
	for i, mod in ipairs(km.mods) do
		if not mod.real then
			for _, key in ipairs(km.sorted) do
				if band(key.vmodmap, lshift(1, i - 1)) ~= 0 then mod.mapping = bor(mod.mapping, key.modmap) end
			end
			km.canonical = bor(km.canonical, mod.mapping)
		end
	end
	for _, ty in ipairs(types) do
		ty.mask = km:resolve_virtual_modifiers(ty.mods)
		local active = {}
		for _, en in ipairs(ty.entries) do
			if not km:unbound(en.mods) then
				en.mask, en.preserve = km:resolve_virtual_modifiers(en.mods), km:resolve_virtual_modifiers(en.preserve)
				active[#active + 1] = en
			end
		end
		ty.entries = active
	end
	for _, key in ipairs(km.sorted) do km.layout_count = math.max(km.layout_count, #key.groups) end
end

-- The real (and canonical) modifiers of a mask: its real modifiers, the
-- mappings of its virtual ones, and its bits beyond the declared
-- modifiers (mod_mask_get_effective / ComputeEffectiveMask).
function Keymap:resolve_virtual_modifiers(mods)
	local mask = bor(band(mods, REAL_ALL), self:mapped(mods))
	if #self.mods < 32 then mask = bor(mask, band(mods, bnot(lshift(1, #self.mods) - 1))) end
	return mask
end

-- The mappings of the virtual modifiers of mods.
function Keymap:mapped(mods)
	local mask = 0
	if band(mods, bnot(REAL_ALL)) == 0 then return mask end
	for i, mod in ipairs(self.mods) do
		if not mod.real and band(mods, lshift(1, i - 1)) ~= 0 then mask = bor(mask, mod.mapping) end
	end
	return mask
end

-- Whether mods names a virtual modifier mapped to nothing.
function Keymap:unbound(mods)
	for i, mod in ipairs(self.mods) do
		if mod.mapping == 0 and band(mods, lshift(1, i - 1)) ~= 0 then return true end
	end
	return false
end

-- A state mask in canonical form (resolve_to_canonical_mods).
function Keymap:canonicalize(mods)
	return bor(band(mods, self.canonical), self:mapped(band(mods, bnot(self.canonical))))
end

function Keymap:compute_effective_modifiers(depressed, latched, locked)
	return bor(self:canonicalize(depressed or 0), self:canonicalize(latched or 0), self:canonicalize(locked or 0))
end

-- The effective group of a state's group in this keymap.
function Keymap:compute_effective_layout(group)
	local n = self.layout_count
	if n == 0 then return 0 end
	return group % n
end

function Keymap:find_virtual_modifier_mapping(name)
	for _, mod in ipairs(self.mods) do
		if not mod.real and mod.name == name then return mod.mapping end
	end
	return nil
end

-- The group a key uses for an effective group (XkbWrapGroupIntoRange); 1-based.
local function key_group(key, group)
	--: is(key, Key)
	--: returns(Number)
	local n = #key.groups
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
function Keymap:find_keysyms(code, mods, group)
	local key = self.keys_by_keycode[code]
	if not key or #key.groups == 0 then return nil end
	local gi = key_group(key, group)
	local g = key.groups[gi]
	if not g then return nil end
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
		for i, s in ipairs(syms) do upper[i] = keysyms.convert_to_uppercase(s) end
		syms = upper
	end
	return syms, level, gi
end

-- Text format ------------------------------------------------------------

function M.parse_keymap(text)
	local tokens, unreadable = lex(text)
	if not tokens then return nil, unreadable end
	refused = nil
	local worked, keymap_or_why = pcall(function()
		local sections = setmetatable({ kinds = tokens.kinds, texts = tokens.texts, i = 1 }, P):file()
		local mods = new_mods()
		local codes = compile_keycodes(sections.xkb_keycodes or {})
		local types = compile_types(mods, sections.xkb_types or {})
		local interprets = compile_compat(mods, sections.xkb_compatibility or {})
		local keys, sorted = compile_symbols(mods, codes, types, sections.xkb_symbols or {})
		local km = setmetatable({ mods = mods, keys_by_keycode = keys, sorted = sorted, canonical = REAL_ALL, layout_count = 0 }, Keymap)
		map_modifiers(km, codes, sections.xkb_symbols or {})
		derive(km, interprets, types.list)
		return km
	end)
	if worked then return keymap_or_why end
	if refused then return nil, "xkb keymap: " .. refused end
	error(keymap_or_why, 0)
end

return M
