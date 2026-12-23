-- Fontconfig's configuration (fonts-conf(5)) read without libfontconfig:
-- the font directories, <selectfont> and the <match target="pattern"> rules
-- (with <alias>), evaluated as fontconfig 2.18 does (fcxml.c, fccfg.c).
-- <match target="font"> and target="scan" rules are parsed but not run.
local path = require("system.path")
local utf8 = require("unicode.utf8")

local M = {}

-- XML ------------------------------------------------------------------

local ENTITIES = { lt = "<", gt = ">", amp = "&", quot = '"', apos = "'" }

local function decode(s)
	if not s:find("&", 1, true) then return s end
	local out, i = {}, 1
	while true do
		local amp = s:find("&", i, true)
		if not amp then break end
		out[#out + 1] = s:sub(i, amp - 1)
		local ref, after = s:match("^&([^;&%s]+);()", amp)
		if not ref then return nil, "stray '&'" end
		local r
		if ref:sub(1, 2) == "#x" then
			r = ref:match("^#x(%x+)$") and tonumber(ref:sub(3), 16)
		elseif ref:sub(1, 1) == "#" then
			r = ref:match("^#(%d+)$") and tonumber(ref:sub(2))
		else
			r = ENTITIES[ref]
		end
		if not r or (type(r) == "number" and (r == 0 or r > 0x10FFFF)) then
			return nil, "unknown reference &" .. ref .. ";"
		end
		out[#out + 1] = type(r) == "number" and utf8.char(r) or r
		i = after
	end
	out[#out + 1] = s:sub(i)
	return table.concat(out)
end

-- Parses an XML document into its root element: { name, attr = { name =
-- value }, kids = { elements }, text = the character data directly inside
-- it }. Returns nil plus a message when it isn't well-formed.
function M.parse_xml(text)
	text = text:gsub("\r\n?", "\n")
	if text:sub(1, 3) == "\239\187\191" then text = text:sub(4) end
	local doc = { kids = {} }
	local stack, texts = { doc }, { {} }
	local pos, n = 1, #text
	local function fail(msg)
		local line = select(2, text:sub(1, pos):gsub("\n", "")) + 1
		return nil, ("line %d: %s"):format(line, msg)
	end
	local function add_text(s)
		if #stack == 1 then
			if s:find("%S") then return false end
		else
			local t = texts[#texts]
			t[#t + 1] = s
		end
		return true
	end
	while pos <= n do
		local lt = text:find("<", pos, true)
		local chunk = text:sub(pos, (lt or n + 1) - 1)
		if chunk ~= "" then
			local d, err = decode(chunk)
			if not d then return fail(err) end
			if not add_text(d) then return fail("text outside the root element") end
		end
		if not lt then break end
		pos = lt
		if text:sub(lt, lt + 3) == "<!--" then
			local e = text:find("-->", lt + 4, true)
			if not e then return fail("unterminated comment") end
			pos = e + 3
		elseif text:sub(lt, lt + 8) == "<![CDATA[" then
			local e = text:find("]]>", lt + 9, true)
			if not e then return fail("unterminated CDATA section") end
			if not add_text(text:sub(lt + 9, e - 1)) then return fail("text outside the root element") end
			pos = e + 3
		elseif text:sub(lt, lt + 1) == "<?" then
			local e = text:find("?>", lt + 2, true)
			if not e then return fail("unterminated processing instruction") end
			pos = e + 2
		elseif text:sub(lt, lt + 8) == "<!DOCTYPE" then
			local i, depth = lt + 9, 0
			while true do
				local c = text:sub(i, i)
				if c == "" then return fail("unterminated DOCTYPE") end
				if c == '"' or c == "'" then
					i = text:find(c, i + 1, true)
					if not i then return fail("unterminated DOCTYPE") end
				elseif c == "[" then
					depth = depth + 1
				elseif c == "]" then
					depth = depth - 1
				elseif c == ">" and depth <= 0 then
					break
				end
				i = i + 1
			end
			pos = i + 1
		elseif text:sub(lt + 1, lt + 1) == "/" then
			local name, after = text:match("^</([^%s>]+)%s*>()", lt)
			if not name then return fail("malformed end tag") end
			local el = stack[#stack]
			if #stack == 1 or el.name ~= name then return fail("mismatched </" .. name .. ">") end
			stack[#stack] = nil
			el.text = table.concat(table.remove(texts))
			pos = after
		else
			local name, i = text:match("^<([%a_:][^%s/>]*)()", lt)
			if not name then return fail("malformed tag") end
			local attr, empty = {}, false
			while true do
				local ws = text:match("^%s*()", i)
				if text:sub(ws, ws) == ">" then
					i = ws + 1
					break
				elseif text:sub(ws, ws + 1) == "/>" then
					i, empty = ws + 2, true
					break
				end
				if ws == i then return fail("malformed attribute in <" .. name .. ">") end
				local an, q, vstart = text:match("^([^%s=/>]+)%s*=%s*(['\"])()", ws)
				if not an then return fail("malformed attribute in <" .. name .. ">") end
				local close = text:find(q, vstart, true)
				if not close then return fail("unterminated attribute value") end
				local v, err = decode((text:sub(vstart, close - 1):gsub("[\t\n]", " ")))
				if not v then return fail(err) end
				attr[an] = v
				i = close + 1
			end
			if #stack == 1 and #doc.kids > 0 then return fail("more than one root element") end
			local el = { name = name, attr = attr, kids = {}, text = "" }
			local parent = stack[#stack]
			parent.kids[#parent.kids + 1] = el
			if not empty then
				stack[#stack + 1] = el
				texts[#texts + 1] = {}
			end
			pos = i
		end
	end
	if #stack > 1 then return fail("unclosed <" .. stack[#stack].name .. ">") end
	if not doc.kids[1] then return fail("no root element") end
	return doc.kids[1]
end

-- Values ---------------------------------------------------------------
-- Fontconfig values as Lua values: string, number (integer and double),
-- boolean, langset (a set of lowercase language tags), matrix; nil is
-- FcTypeVoid.

local LANGSET = { __name = "langset" }
local MATRIX = { __name = "matrix" }

local function vtype(v)
	local t = type(v)
	if t == "table" then
		local mt = getmetatable(v)
		return mt and mt.__name or "unknown"
	end
	if t == "nil" then return "void" end
	return t
end

local function lower(s) return (s:gsub("%u", string.lower)) end

local function langset(tags)
	local set, seen = setmetatable({}, LANGSET), {}
	for _, t in ipairs(tags) do
		t = lower(t)
		if not seen[t] then
			seen[t] = true
			set[#set + 1] = t
		end
	end
	return set
end

-- A langset from its name form ("ja", "en|fr").
local function langset_of(s)
	local tags = {}
	for t in s:gmatch("[^|]+") do tags[#tags + 1] = t end
	return langset(tags)
end

local function matrix(xx, xy, yx, yy) return setmetatable({ xx = xx, xy = xy, yx = yx, yy = yy }, MATRIX) end
local IDENTITY = matrix(1, 0, 0, 1)

-- FcLangContains: the same language, and the same territory or one of
-- them has none.
local function lang_contains(super, sub)
	if super == sub then return true end
	if #super > #sub then return super:sub(1, #sub) == sub and super:sub(#sub + 1, #sub + 1) == "-" end
	return sub:sub(1, #super) == super and sub:sub(#super + 1, #super + 1) == "-"
end

local function langset_contains(a, b)
	for _, lb in ipairs(b) do
		local found = false
		for _, la in ipairs(a) do
			if lang_contains(la, lb) then
				found = true
				break
			end
		end
		if not found then return false end
	end
	return true
end

local function langset_equal(a, b)
	if #a ~= #b then return false end
	local set = {}
	for _, t in ipairs(a) do set[t] = true end
	for _, t in ipairs(b) do
		if not set[t] then return false end
	end
	return true
end

local function langset_union(a, b)
	local tags = {}
	for _, t in ipairs(a) do tags[#tags + 1] = t end
	for _, t in ipairs(b) do tags[#tags + 1] = t end
	return langset(tags)
end

local function langset_subtract(a, b)
	local drop, tags = {}, {}
	for _, t in ipairs(b) do drop[t] = true end
	for _, t in ipairs(a) do
		if not drop[t] then tags[#tags + 1] = t end
	end
	return langset(tags)
end

-- FcConfigPromote: v converted for comparison with a value of type other.
local function promote(v, other)
	local t = vtype(v)
	if t == "void" then
		if other == "matrix" then return IDENTITY end
		if other == "langset" then return langset({}) end
	elseif t == "string" and other == "langset" then
		return langset({ v })
	end
	return v
end

-- Case-insensitive comparison folds ASCII only; fontconfig also folds the
-- rest of Unicode by its case table.
local function fold(s, blanks)
	s = lower(s)
	if blanks then s = s:gsub(" ", "") end
	return s
end

-- FcConfigCompareValue. op is a compare name: eq, not_eq, less, less_eq,
-- more, more_eq, contains, not_contains, or listing (FcOpListing: eq for
-- strings, contains otherwise).
local function compare(l, op, r, blanks)
	local lt, rt = vtype(l), vtype(r)
	if lt ~= rt then
		l = promote(l, rt)
		lt = vtype(l)
		r = promote(r, lt)
		rt = vtype(r)
		if lt ~= rt then return op == "not_eq" or op == "not_contains" end
	end
	if lt == "number" then
		if op == "eq" or op == "contains" or op == "listing" then return l == r end
		if op == "not_eq" or op == "not_contains" then return l ~= r end
		if op == "less" then return l < r end
		if op == "less_eq" then return l <= r end
		if op == "more" then return l > r end
		if op == "more_eq" then return l >= r end
	elseif lt == "boolean" then
		if op == "eq" or op == "contains" or op == "listing" or op == "less_eq" or op == "more_eq" then
			return l == r
		end
		if op == "not_eq" or op == "not_contains" then return l ~= r end
	elseif lt == "string" then
		if op == "eq" or op == "listing" then return fold(l, blanks) == fold(r, blanks) end
		if op == "not_eq" then return fold(l, blanks) ~= fold(r, blanks) end
		if op == "contains" then return lower(l):find(lower(r), 1, true) ~= nil end
		if op == "not_contains" then return lower(l):find(lower(r), 1, true) == nil end
	elseif lt == "matrix" then
		local same = l.xx == r.xx and l.xy == r.xy and l.yx == r.yx and l.yy == r.yy
		if op == "eq" or op == "contains" or op == "listing" then return same end
		if op == "not_eq" or op == "not_contains" then return not same end
	elseif lt == "langset" then
		if op == "contains" or op == "listing" then return langset_contains(l, r) end
		if op == "not_contains" then return not langset_contains(l, r) end
		if op == "eq" then return langset_equal(l, r) end
		if op == "not_eq" then return not langset_equal(l, r) end
	elseif lt == "void" then
		return op == "eq" or op == "contains" or op == "listing"
	end
	return false
end

-- Objects and constants ------------------------------------------------

-- The value types of fontconfig's built-in objects (fcobjs.h); others
-- accept any value.
local OBJECT_TYPES = {}
for t, names in pairs({
	string = "family familylang style stylelang fullname fullnamelang foundry file rasterizer capability "
		.. "fontformat namelang fontfeatures prgname hash postscriptname fontvariations desktop fontwrapper",
	number = "slant weight width size aspect pixelsize spacing hintstyle index dpi rgba scale charwidth "
		.. "charheight fontversion lcdfilter order genericfamily",
	boolean = "antialias hinting verticallayout autohint globaladvance outline scalable minspace embolden "
		.. "embeddedbitmap decorative color symbol variable fonthashint namedinstance",
	matrix = "matrix",
	charset = "charset",
	langset = "lang",
}) do
	for name in names:gmatch("%S+") do OBJECT_TYPES[name] = t end
end

local function valid_type(object, v)
	local want = OBJECT_TYPES[object]
	if not want then return true end
	local t = vtype(v)
	return t == want or (want == "langset" and t == "string")
end

-- Named constants by object (fc-const/fcconst.list); bool objects' constants are FcTrue (1).
local CONSTANTS = {
	weight = {
		thin = 0, extralight = 40, ultralight = 40, light = 50, demilight = 55, semilight = 55, book = 75,
		regular = 80, normal = 80, medium = 100, demibold = 180, semibold = 180, bold = 200,
		extrabold = 205, ultrabold = 205, black = 210, heavy = 210, extrablack = 215, ultrablack = 215,
	},
	slant = { roman = 0, italic = 100, oblique = 110 },
	width = {
		ultracondensed = 50, extracondensed = 63, condensed = 75, semicondensed = 87, normal = 100,
		semiexpanded = 113, expanded = 125, extraexpanded = 150, ultraexpanded = 200,
	},
	spacing = { proportional = 0, dual = 90, mono = 100, charcell = 110 },
	rgba = { unknown = 0, rgb = 1, bgr = 2, vrgb = 3, vbgr = 4, none = 5 },
	hintstyle = { hintnone = 0, hintslight = 1, hintmedium = 2, hintfull = 3 },
	lcdfilter = { lcdnone = 0, lcddefault = 1, lcdlight = 2, lcdlegacy = 3 },
	genericfamily = {
		serif = 1, ["sans-serif"] = 2, monospace = 3, cursive = 4, fantasy = 5, ["system-ui"] = 6,
		["ui-serif"] = 7, ["ui-sans-serif"] = 8, ["ui-monospace"] = 9, ["ui-rounded"] = 10, emoji = 11,
		math = 12, fangsong = 13,
	},
}
for _, name in ipairs({ "antialias", "hinting", "verticallayout", "autohint", "globaladvance", "outline",
	"scalable", "minspace", "embolden", "embeddedbitmap", "decorative" }) do
	CONSTANTS[name] = { [name] = 1 }
end

-- Constants by name alone, for <patelt>; a name several objects define is ambiguous (false).
local GLOBAL_CONSTANTS = {}
for _, names in pairs(CONSTANTS) do
	for name, v in pairs(names) do
		if GLOBAL_CONSTANTS[name] == nil then GLOBAL_CONSTANTS[name] = v else GLOBAL_CONSTANTS[name] = false end
	end
end

local function constant_for(name, object)
	local c = CONSTANTS[object]
	return c and c[lower(name)]
end

-- Expressions ----------------------------------------------------------
-- { op = "value", v } | { op = "name", object, target } | { op = "const", name }
-- | { op = "nil" } | { op = "matrix", xx, xy, yx, yy } (expressions)
-- | { op = <binary>, left, right } | { op = <unary>, left }
-- | { op = "unsupported" } (a value this module doesn't model).

local function eval(p, object, e)
	local op = e.op
	if op == "value" then return e.v end
	if op == "name" then
		if e.target == "font" then return nil end
		local l = p[e.object]
		return l and l[1] and l[1].v
	end
	if op == "const" then return constant_for(e.name, object) end
	if op == "nil" or op == "comma" then return nil end
	if op == "matrix" then
		local m = {}
		for _, k in ipairs({ "xx", "xy", "yx", "yy" }) do
			m[k] = eval(p, object, e[k])
			if type(m[k]) ~= "number" then return nil end
		end
		return matrix(m.xx, m.xy, m.yx, m.yy)
	end
	if op == "quest" then
		local c = eval(p, object, e.left)
		if type(c) ~= "boolean" or e.right.op ~= "quest" then return nil end
		return eval(p, object, c and e.right.left or e.right.right)
	end
	if op == "eq" or op == "not_eq" or op == "less" or op == "less_eq" or op == "more" or op == "more_eq"
		or op == "contains" or op == "not_contains" then
		return compare(eval(p, object, e.left), op, eval(p, object, e.right), false)
	end
	if op == "or" or op == "and" or op == "plus" or op == "minus" or op == "times" or op == "divide" then
		local l = eval(p, object, e.left)
		local r = eval(p, object, e.right)
		l = promote(l, vtype(r))
		r = promote(r, vtype(l))
		local t = vtype(l)
		if t ~= vtype(r) then return nil end
		if t == "number" then
			if op == "plus" then return l + r end
			if op == "minus" then return l - r end
			if op == "times" then return l * r end
			if op == "divide" then return l / r end
		elseif t == "boolean" then
			if op == "or" then return l or r end
			if op == "and" then return l and r end
		elseif t == "string" then
			if op == "plus" then return l .. r end
		elseif t == "matrix" then
			if op == "times" then
				return matrix(l.xx * r.xx + l.xy * r.yx, l.xx * r.xy + l.xy * r.yy,
					l.yx * r.xx + l.yy * r.yx, l.yx * r.xy + l.yy * r.yy)
			end
		elseif t == "langset" then
			if op == "plus" then return langset_union(l, r) end
			if op == "minus" then return langset_subtract(l, r) end
		end
		return nil
	end
	local v = eval(p, object, e.left)
	if op == "not" then
		if type(v) == "boolean" then return not v end
		return nil
	end
	if type(v) ~= "number" then return nil end
	if op == "floor" then return math.floor(v) end
	if op == "ceil" then return math.ceil(v) end
	if op == "round" then return math.floor(v + 0.5) end
	if op == "trunc" then return v >= 0 and math.floor(v) or -math.floor(-v) end
	return nil
end

local function unsupported(e)
	if not e then return false end
	if e.op == "unsupported" then return true end
	if e.op == "matrix" then
		return unsupported(e.xx) or unsupported(e.xy) or unsupported(e.yx) or unsupported(e.yy)
	end
	return unsupported(e.left) or unsupported(e.right)
end

-- Configuration elements -------------------------------------------------
-- Each element is handled after its children, from the items they pushed
-- (fontconfig's value stack, scoped to the parent element), and pushes at
-- most one item to its own parent.

-- FcNameBool: true, false, "dontcare", or nil when s isn't a boolean.
local function lex_bool(s)
	local c0 = lower(s:sub(1, 1))
	if c0 == "t" or c0 == "y" or c0 == "1" then return true end
	if c0 == "f" or c0 == "n" or c0 == "0" then return false end
	if c0 == "d" or c0 == "x" or c0 == "2" then return "dontcare" end
	if c0 == "o" then
		local c1 = lower(s:sub(2, 2))
		if c1 == "n" then return true end
		if c1 == "f" then return false end
		if c1 == "r" then return "dontcare" end
	end
	return nil
end

-- An attribute as FcConfigLexBool reads it: a missing or invalid value is false.
local function attr_bool(node, name)
	local s = node.attr[name]
	return s ~= nil and (lex_bool(s) or false) ~= false
end

-- strtol with base 0, required to consume the whole string.
local function parse_int(s)
	local sign, body = s:match("^%s*([+-]?)(.*)$")
	local n
	if body:match("^0[xX]%x+$") then
		n = tonumber(body:sub(3), 16)
	elseif body:match("^0[0-7]*$") then
		n = tonumber(body, 8)
	elseif body:match("^[1-9]%d*$") then
		n = tonumber(body)
	end
	if n and sign == "-" then n = -n end
	return n
end

local function is_nil(node) return attr_bool(node, "xsi:nil") end

-- FcPopExpr: the expression of an item, or nil for one that has none.
local function item_expr(it)
	local tag = it.tag
	if tag == "string" or tag == "family" then return { op = "value", v = it.v } end
	if tag == "value" or tag == "expr" or tag == "prefer" or tag == "accept" or tag == "default" then
		return it.expr
	end
	if tag == "name" then return { op = "name", object = it.object, target = it.target } end
	if tag == "const" then return { op = "const", name = it.v } end
	if tag == "nil" then return { op = "nil" } end
	return nil
end

-- FcPopBinary: the items from the last back to the first one without an
-- expression, folded right to left with op.
local function pop_binary(items, op)
	local expr
	for i = #items, 1, -1 do
		local left = item_expr(items[i])
		if not left then break end
		expr = expr and { op = op, left = left, right = expr } or left
	end
	return expr
end

local QUALS = { any = true, all = true, first = true, not_first = true }
local COMPARES = {
	eq = true, not_eq = true, less = true, less_eq = true, more = true, more_eq = true,
	contains = true, not_contains = true,
}
local MODES = {
	assign = true, assign_replace = true, prepend = true, prepend_first = true, append = true,
	append_last = true, delete = true, delete_all = true,
}
local BINDINGS = { weak = true, strong = true, same = true }
local TARGETS = { pattern = true, font = true, scan = true }

local H = {}

local function value_item(v) return { tag = "value", expr = { op = "value", v = v } } end

function H.string(_, node) return is_nil(node) and { tag = "nil" } or { tag = "string", v = node.text } end
function H.const(_, node) return is_nil(node) and { tag = "nil" } or { tag = "const", v = node.text } end
function H.glob(_, node) return is_nil(node) and { tag = "nil" } or { tag = "glob", v = node.text } end
function H.family(_, node) return { tag = "family", v = node.text } end

function H.int(L, node)
	if is_nil(node) then return { tag = "nil" } end
	local n = parse_int(node.text)
	if not n then return L:warn(node, "not a valid integer: " .. node.text) end
	return value_item(n)
end

function H.double(L, node)
	if is_nil(node) then return { tag = "nil" } end
	local n = not node.text:find("%s$") and tonumber(node.text)
	if not n then return L:warn(node, "not a valid double: " .. node.text) end
	return value_item(n)
end

function H.bool(_, node)
	if is_nil(node) then return { tag = "nil" } end
	local b = lex_bool(node.text)
	if b == "dontcare" then return { tag = "value", expr = { op = "unsupported" } } end
	return value_item(b == true)
end

function H.name(L, node)
	local target = node.attr.target or "default"
	if target ~= "pattern" and target ~= "font" and target ~= "default" then
		return L:warn(node, "invalid name target " .. target)
	end
	return { tag = "name", object = node.text, target = target }
end

function H.matrix(L, node, items)
	if #items ~= 4 then return L:warn(node, "a matrix needs four values") end
	local m = { op = "matrix" }
	for i, k in ipairs({ "xx", "xy", "yx", "yy" }) do
		m[k] = item_expr(items[i])
		if not m[k] then return L:warn(node, "invalid matrix element") end
	end
	return { tag = "value", expr = m }
end

function H.langset(_, node, items)
	if is_nil(node) then return nil end
	local tags = {}
	for _, it in ipairs(items) do
		if it.tag == "string" then tags[#tags + 1] = it.v end
	end
	if #tags == 0 then return nil end
	return value_item(langset(tags))
end

function H.charset() return { tag = "value", expr = { op = "unsupported" } } end
H.range = H.charset

for _, op in ipairs({ "or", "and", "eq", "not_eq", "less", "less_eq", "more", "more_eq", "contains",
	"not_contains", "plus", "minus", "times", "divide" }) do
	H[op] = function(_, _, items)
		local e = pop_binary(items, op)
		return e and { tag = "expr", expr = e }
	end
end
H["if"] = function(_, _, items)
	local e = pop_binary(items, "quest")
	return e and { tag = "expr", expr = e }
end
for _, op in ipairs({ "not", "floor", "ceil", "round", "trunc" }) do
	H[op] = function(_, _, items)
		local operand = items[#items] and item_expr(items[#items])
		return operand and { tag = "expr", expr = { op = op, left = operand } }
	end
end

local function families(L, node, items, tag)
	local expr
	for i = #items, 1, -1 do
		if items[i].tag == "family" then
			local left = item_expr(items[i])
			expr = expr and { op = "comma", left = left, right = expr } or left
		else
			L:warn(node, "non-family")
		end
	end
	return expr and { tag = tag, expr = expr }
end
function H.prefer(L, node, items) return families(L, node, items, "prefer") end
function H.accept(L, node, items) return families(L, node, items, "accept") end
function H.default(L, node, items) return families(L, node, items, "default") end

function H.test(L, node, items)
	local a = node.attr
	local kind = a.target or "default"
	if kind ~= "default" and not TARGETS[kind] then return L:warn(node, "invalid test target " .. kind) end
	local qual = a.qual or "any"
	if not QUALS[qual] then return L:warn(node, "invalid test qual " .. qual) end
	if not a.name then return L:warn(node, "missing test name") end
	local op = a.compare or "eq"
	if not COMPARES[op] then return L:warn(node, "invalid test compare " .. op) end
	local expr = pop_binary(items, "comma")
	if not expr then return L:warn(node, "missing test expression") end
	return {
		tag = "test", kind = kind, qual = qual, object = a.name, op = op,
		blanks = attr_bool(node, "ignore-blanks"), expr = expr,
	}
end

function H.edit(L, node, items)
	local a = node.attr
	if not a.name then return L:warn(node, "missing edit name") end
	local mode = a.mode or "assign"
	if not MODES[mode] then return L:warn(node, "invalid edit mode " .. mode) end
	local binding = a.binding or "weak"
	if not BINDINGS[binding] then return L:warn(node, "invalid binding " .. binding) end
	local expr = pop_binary(items, "comma")
	if mode == "delete" or mode == "delete_all" then expr = nil end
	return { tag = "edit", object = a.name, mode = mode, binding = binding, expr = expr }
end

local function finish_rule(rule, kind)
	for _, r in ipairs(rule) do
		if r.tag == "test" and r.kind == "default" then r.kind = kind end
		if unsupported(r.expr) then rule.unsupported = true end
	end
	return rule
end

function H.match(L, node, items)
	local kind = node.attr.target or "pattern"
	if not TARGETS[kind] then return L:warn(node, "invalid match target " .. kind) end
	local rule = {}
	for _, it in ipairs(items) do
		if it.tag == "test" or it.tag == "edit" then rule[#rule + 1] = it end
	end
	if #rule == 0 then return nil end
	L:add_rule(kind, finish_rule(rule, kind))
end

-- An <alias> is the rule: its <test>s, family eq (ignoring blanks) the
-- alias's family, then prepend <prefer>, append <accept> and append_last
-- <default> to the family list.
function H.alias(L, node, items)
	local binding = node.attr.binding or "weak"
	if not BINDINGS[binding] then return L:warn(node, "invalid binding " .. binding) end
	local family, edits, rule = nil, {}, {}
	for i = #items, 1, -1 do
		local it = items[i]
		if it.tag == "family" then
			local e = item_expr(it)
			family = family and { op = "comma", left = e, right = family } or e
		elseif it.tag == "prefer" or it.tag == "accept" or it.tag == "default" then
			edits[it.tag] = it.expr
		elseif it.tag == "test" then
			table.insert(rule, 1, it)
		end
	end
	if not family then return L:warn(node, "missing family in alias") end
	if not (edits.prefer or edits.accept or edits.default) then return nil end
	rule[#rule + 1] = { tag = "test", kind = "pattern", qual = "any", object = "family", op = "eq", blanks = true, expr = family }
	for _, k in ipairs({ { "prefer", "prepend" }, { "accept", "append" }, { "default", "append_last" } }) do
		if edits[k[1]] then
			rule[#rule + 1] = { tag = "edit", object = "family", mode = k[2], binding = binding, expr = edits[k[1]] }
		end
	end
	L:add_rule("pattern", finish_rule(rule, "pattern"))
end

-- FcPopValue: <patelt> takes the values from the last back to the first
-- one that isn't a value.
function H.patelt(L, node, items)
	local name = node.attr.name
	if not name then return L:warn(node, "missing pattern element name") end
	local values, ok = {}, true
	for i = #items, 1, -1 do
		local it, v = items[i], nil
		if it.tag == "string" then
			v = it.v
		elseif it.tag == "const" then
			v = GLOBAL_CONSTANTS[lower(it.v)] or nil
		elseif it.tag == "value" then
			if it.expr.op == "unsupported" then ok = false else v = it.expr.v end
		end
		if v == nil then break end
		table.insert(values, 1, v)
	end
	return { tag = "pattern", pattern = { [name] = values }, ok = ok }
end

function H.pattern(_, _, items)
	local pat, ok = {}, true
	for _, it in ipairs(items) do
		if it.tag == "pattern" then
			ok = ok and it.ok
			for k, vs in pairs(it.pattern) do
				pat[k] = pat[k] or {}
				for _, v in ipairs(vs) do table.insert(pat[k], v) end
			end
		end
	end
	return { tag = "pattern", pattern = pat, ok = ok }
end

local function select_font(L, items, accept)
	for _, it in ipairs(items) do
		if it.tag == "glob" then
			local g = L:filename(it.v, true)
			if g then table.insert(accept and L.cfg._accept_globs or L.cfg._reject_globs, g) end
		elseif it.tag == "pattern" and it.ok then
			table.insert(accept and L.cfg._accept_patterns or L.cfg._reject_patterns, it.pattern)
		end
	end
end
function H.acceptfont(L, _, items) select_font(L, items, true) end
function H.rejectfont(L, _, items) select_font(L, items, false) end

function H.dir(L, node, _, file)
	if node.text == "" then return L:warn(node, "empty font directory name ignored") end
	for _, d in ipairs(L:prefixed(node.text, node.attr.prefix, file)) do L:add_dir(d) end
end

H["remap-dir"] = function(L, node, _, file)
	if node.text == "" then return L:warn(node, "empty font directory name ignored") end
	local as = node.attr["as-path"]
	if not as then return L:warn(node, "missing as-path in remap-dir") end
	for _, d in ipairs(L:prefixed(node.text, node.attr.prefix, file)) do L:add_dir(d, as) end
end

H["reset-dirs"] = function(L)
	L.cfg.dirs = {}
	L.cfg.remaps = {}
end

function H.include(L, node)
	local name = node.text
	if node.attr.prefix == "xdg" then name = L:xdg_config_home() .. "/" .. name end
	if not L:parse(name, not attr_bool(node, "ignore_missing")) then L.file_error = true end
end

-- Loading --------------------------------------------------------------

local Loader = {}
Loader.__index = Loader

function Loader:warn(node, msg)
	self.cfg.warnings[#self.cfg.warnings + 1] = ("%s: <%s>: %s"):format(self.file or "?", node.name, msg)
	return nil
end

function Loader:add_rule(kind, rule)
	local list = self.cfg._rules[kind]
	list[#list + 1] = rule
end

function Loader:home() return self.getenv("HOME") end

function Loader:xdg_config_home()
	return self.getenv("XDG_CONFIG_HOME") or (self:home() or "") .. "/.config"
end

function Loader:xdg_data_home()
	return self.getenv("XDG_DATA_HOME") or (self:home() or "") .. "/.local/share"
end

function Loader:xdg_data_dirs()
	local env = self.getenv("XDG_DATA_DIRS")
	if not env or env == "" then return { "/usr/local/share", "/usr/share" } end
	local out, seen = {}, {}
	for d in env:gmatch("[^:]+") do
		d = d:match("^(/?.-)/*$")
		if not seen[d] then
			seen[d] = true
			out[#out + 1] = d
		end
	end
	return out
end

-- FcStrCopyFilename: ~ expanded and the path made absolute and canonical;
-- nil when it uses ~ and there is no home. Globs (keep_relative) stay
-- relative.
function Loader:filename(p, keep_relative)
	if p:sub(1, 1) == "~" then
		local home = self:home()
		if not home then return nil end
		p = home .. p:sub(2)
	end
	if path.is_abs(p) then return path.normalize(p) end
	if keep_relative then return p end
	return path.normalize(self.cwd .. "/" .. p)
end

-- The directories a <dir> or <remap-dir> names (_get_real_paths_from_prefix).
function Loader:prefixed(p, prefix, file)
	local parent, extra
	if prefix == "xdg" then
		parent, extra = self:xdg_data_home(), self:xdg_data_dirs()
	elseif prefix == "relative" then
		parent = path.dirname(self.files.realpath(file) or file)
	end
	local out = { parent and parent .. "/" .. p or p }
	for _, d in ipairs(extra or {}) do
		local full = d .. "/" .. p
		if full ~= out[1] then out[#out + 1] = full end
	end
	return out
end

-- A directory named again moves to the end, as FcStrSetAddFilenamePairWithSalt does.
function Loader:add_dir(d, as)
	d = self:filename(d)
	if not d then return end
	local dirs = self.cfg.dirs
	for i = #dirs, 1, -1 do
		if dirs[i] == d then table.remove(dirs, i) end
	end
	dirs[#dirs + 1] = d
	self.cfg.remaps[d] = as
end

-- FcConfigGetFilename: the file name refers to, searched for in
-- $FONTCONFIG_PATH and the default path when relative. Also returns the
-- paths tried.
function Loader:find(name)
	if name == nil or name == "" then name = self.getenv("FONTCONFIG_FILE") or "fonts.conf" end
	local function at(dir, file)
		if dir == "" or (dir:sub(-1) ~= "/" and file:sub(1, 1) ~= "/") then return dir .. "/" .. file end
		return dir .. file
	end
	local candidates = {}
	if name:sub(1, 1) == "/" then
		candidates[1] = name
	elseif name:sub(1, 1) == "~" then
		local home = self:home()
		if home then candidates[1] = at(home, name:sub(2)) end
	else
		local env = self.getenv("FONTCONFIG_PATH")
		if env and env ~= "" then
			local i = 1
			while i <= #env do
				local colon = env:find(":", i, true) or #env + 1
				candidates[#candidates + 1] = at(env:sub(i, colon - 1), name)
				i = colon + 1
			end
		end
		candidates[#candidates + 1] = at(self.default_path, name)
	end
	for _, c in ipairs(candidates) do
		if self.files.kind(c) then return c, candidates end
	end
	return nil, candidates
end

-- _FcConfigParse: loads a file or a directory of [0-9]*.conf files, each
-- at most once. Returns false on a failure when complain is set.
function Loader:parse(name, complain)
	local filename, tried = self:find(name)
	for _, c in ipairs(tried) do
		if c == filename then break end
		self.cfg.missing[#self.cfg.missing + 1] = c
	end
	if not filename then
		if complain then self:fail(("cannot load config file %q: file not found"):format(name or "")) end
		return not complain
	end
	local real = self.files.realpath(filename) or filename
	if self.seen[real] then return true end
	self.seen[real] = true
	self.cfg.files[#self.cfg.files + 1] = filename
	if self.files.kind(real) == "dir" then
		-- Fontconfig lists a directory under the name it was found by, a link in its last component resolved.
		local linked = self.files.is_link(filename)
		return self:parse_dir(linked and real or filename, complain)
	end
	local text, err = self.files.read_file(real)
	local root
	if text then root, err = M.parse_xml(text) end
	if not root then
		if complain then self:fail(filename .. ": " .. tostring(err)) end
		return not complain
	end
	local saved_file, saved_error = self.file, self.file_error
	self.file, self.file_error = filename, false
	self:run(root, filename)
	local ok = not self.file_error
	self.file, self.file_error = saved_file, saved_error
	return ok or not complain
end

function Loader:parse_dir(dir, complain)
	local entries, err = self.files.list(dir)
	if not entries then
		if complain then self:fail(err) end
		return not complain
	end
	local names = {}
	for _, e in ipairs(entries) do
		if e.name:match("^%d.*%.conf$") and #e.name > 5 then names[#names + 1] = e.name end
	end
	table.sort(names)
	for _, n in ipairs(names) do
		if not self:parse(dir .. "/" .. n, complain) then return not complain end
	end
	return true
end

function Loader:fail(msg)
	self.cfg.errors[#self.cfg.errors + 1] = msg
end

function Loader:run(node, file)
	local items = {}
	for _, kid in ipairs(node.kids) do
		local it = self:run(kid, file)
		if it then items[#items + 1] = it end
	end
	local h = H[node.name]
	if h then return h(self, node, items, file) end
end

-- Patterns -------------------------------------------------------------
-- A pattern inside this module maps an object name to a list of
-- { v = value, b = binding }.

local function import(pattern, binding)
	local p = {}
	for k, vs in pairs(pattern) do
		if type(vs) ~= "table" or getmetatable(vs) then vs = { vs } end
		local list = {}
		for _, v in ipairs(vs) do
			if k == "lang" and type(v) == "string" then v = langset_of(v) end
			list[#list + 1] = { v = v, b = binding }
		end
		if #list > 0 then p[k] = list end
	end
	return p
end

local function export_value(v)
	local t = vtype(v)
	if t == "langset" then return table.concat(v, "|") end
	if t == "matrix" then return { xx = v.xx, xy = v.xy, yx = v.yx, yy = v.yy } end
	return v
end

local function index_of(list, node)
	if not list then return nil end
	for i, n in ipairs(list) do
		if n == node then return i end
	end
end

-- FcConfigAdd: inserts nodes after (append) or before position, or at the
-- end or start without one. Fails, adding nothing, when a value doesn't
-- suit the object.
local function add(list, position, append, nodes, object)
	if #nodes == 0 then return false end
	for _, n in ipairs(nodes) do
		if not valid_type(object, n.v) then return false end
	end
	local same = position and position.b or "weak"
	for _, n in ipairs(nodes) do
		if n.b == "same" then n.b = same end
	end
	local at = index_of(list, position)
	if at then
		at = append and at + 1 or at
	else
		at = (append or position) and #list + 1 or 1
	end
	for i, n in ipairs(nodes) do table.insert(list, at + i - 1, n) end
	return true
end

local function remove(list, node)
	local i = index_of(list, node)
	if i then table.remove(list, i) end
end

local function pattern_add(p, object, nodes, append)
	if #nodes == 0 then return end
	p[object] = p[object] or {}
	add(p[object], nil, append, nodes, object)
end

-- FcConfigValues: the edit's values with void ones dropped.
local function edit_values(p, object, e, binding)
	local out = {}
	while e do
		local x
		if e.op == "comma" then
			x, e = e.left, e.right
		else
			x, e = e, nil
		end
		local v = eval(p, object, x)
		if v ~= nil then out[#out + 1] = { v = v, b = binding } end
	end
	return out
end

local function family_has(values, s, blanks)
	if type(s) ~= "string" then return false end
	s = fold(s, blanks)
	for _, n in ipairs(values) do
		if type(n.v) == "string" and fold(n.v, blanks) == s then return true end
	end
	return false
end

-- FcConfigMatchValueList: the first value of the list the test matches,
-- or nil. For family eq and qual="all" not_eq, fontconfig consults its
-- family table first, which also decides the result.
local function match_values(p, t, values)
	local ret
	local e = t.expr
	while e do
		local x
		if e.op == "comma" then
			x, e = eval(p, t.object, e.left), e.right
		else
			x, e = eval(p, t.object, e), nil
		end
		local decided = false
		if t.object == "family" then
			if t.op == "eq" and not family_has(values, x, t.blanks) then
				ret, decided = nil, true
			elseif t.op == "not_eq" and t.qual == "all" then
				ret = not family_has(values, x, t.blanks) and values[1] or nil
				decided = true
			end
		end
		if not decided then
			for _, n in ipairs(values) do
				if compare(n.v, t.op, x, t.blanks) then
					ret = ret or n
					if t.qual ~= "all" then break end
				elseif t.qual == "all" then
					ret = nil
					break
				end
			end
		end
	end
	return ret
end

-- One rule of FcConfigSubstituteWithPat for kind "pattern".
local function apply(p, rule)
	local elt, value, tst = {}, {}, {}
	for _, r in ipairs(rule) do
		local object = r.object
		if r.tag == "test" then
			local e = p[object]
			if not elt[object] and r.kind == "pattern" then
				elt[object], tst[object] = e, r
			end
			if not e then
				if r.qual ~= "all" then return end
				value[object] = nil
			else
				local vl = match_values(p, r, e)
				if not value[object] and r.kind == "pattern" then value[object] = vl end
				if not vl or (r.qual == "first" and vl ~= e[1]) or (r.qual == "not_first" and vl == e[1]) then
					return
				end
			end
		else
			local l = edit_values(p, object, r.expr, r.binding)
			if tst[object] then elt[object] = p[tst[object].object] end
			local list, pos = elt[object], value[object]
			-- A position no longer in the list (left by a delete) is where
			-- fontconfig's behavior is undefined; it counts as none.
			if pos and not index_of(list, pos) then pos = nil end
			local mode = r.mode
			if mode == "assign" and pos then
				add(list, pos, true, l, object)
				remove(list, pos)
				value[object] = l[1] and index_of(list, l[1]) and l[1] or nil
			elseif mode == "assign" or mode == "assign_replace" then
				p[object] = nil
				pattern_add(p, object, l, true)
				value[object] = nil
			elseif mode == "prepend" and pos then
				add(list, pos, false, l, object)
			elseif mode == "prepend" or mode == "prepend_first" then
				pattern_add(p, object, l, false)
			elseif mode == "append" and pos then
				add(list, pos, true, l, object)
			elseif mode == "append" or mode == "append_last" then
				pattern_add(p, object, l, true)
			elseif mode == "delete" and pos then
				remove(list, pos)
				value[object] = nil
			else
				p[object] = nil
			end
			if p[object] and #p[object] == 0 then p[object] = nil end
		end
	end
end

-- Configuration --------------------------------------------------------

local Config = {}
Config.__index = Config

-- Runs the <match target="pattern"> rules and aliases, in configuration
-- order, over a copy of pattern ({ object = value or list of values };
-- lang values are language tags, "a|b" for a set). Returns the resulting
-- pattern (lists of values; lang as tags) and the binding of each value
-- ({ object = { "strong" | "weak", ... } }; the given values are strong).
-- Unlike FcConfigSubstitute it doesn't append the locale's languages to
-- lang or set prgname: the caller puts those in the pattern.
function Config:substitute(pattern)
	local p = import(pattern, "strong")
	for _, rule in ipairs(self._rules.pattern) do
		if not rule.unsupported then apply(p, rule) end
	end
	local out, bindings = {}, {}
	for k, list in pairs(p) do
		local vs, bs = {}, {}
		for i, n in ipairs(list) do
			vs[i], bs[i] = export_value(n.v), n.b
		end
		out[k], bindings[k] = vs, bs
	end
	return out, bindings
end

local function glob_match(glob, s, gi, si)
	gi, si = gi or 1, si or 1
	while gi <= #glob do
		local c = glob:sub(gi, gi)
		if c == "*" then
			for k = si, #s + 1 do
				if glob_match(glob, s, gi + 1, k) then return true end
			end
			return false
		elseif c == "?" then
			if si > #s then return false end
		elseif s:sub(si, si) ~= c then
			return false
		end
		gi, si = gi + 1, si + 1
	end
	return si > #s
end

local function any_glob(globs, s)
	for _, g in ipairs(globs) do
		if glob_match(g, s) then return true end
	end
	return false
end

-- FcConfigAcceptFilename: whether the <selectfont> globs admit a font
-- file or directory path. An <acceptfont> glob overrides a <rejectfont> one.
function Config:accept_filename(file)
	if any_glob(self._accept_globs, file) then return true end
	return not any_glob(self._reject_globs, file)
end

-- FcListPatternMatchAny: every value of every element of pat is matched
-- by some value of the font's element.
local function pattern_matches(pat, font)
	for object, values in pairs(pat) do
		if object ~= "namelang" then
			local fe = font[object]
			if not fe then return false end
			for _, pv in ipairs(values) do
				local found = false
				for _, fv in ipairs(fe) do
					if compare(fv.v, "listing", pv, true) then
						found = true
						break
					end
				end
				if not found then return false end
			end
		end
	end
	return true
end

local function any_pattern(pats, font)
	for _, pat in ipairs(pats) do
		if pattern_matches(pat, font) then return true end
	end
	return false
end

-- Whether <selectfont> admits a font: props.file by the globs, then props
-- by the patterns (values as for substitute). Within each, an
-- <acceptfont> overrides a <rejectfont>.
function Config:accept(props)
	if props.file and not self:accept_filename(props.file) then return false end
	local font = import(props, "strong")
	if any_pattern(self._accept_patterns, font) then return true end
	return not any_pattern(self._reject_patterns, font)
end

-- Loads the configuration as libfontconfig finds it: $FONTCONFIG_FILE,
-- else fonts.conf; a relative name is looked for in $FONTCONFIG_PATH's
-- directories, then default_path. opts: getenv(name); files: system.files'
-- read_file, list, kind, realpath and is_link; cwd: the working directory,
-- for relative names; default_path: the last directory of
-- $FONTCONFIG_PATH in a usual build of fontconfig, /etc/fonts.
--
-- Returns nil plus a message when there's no configuration file, else cfg:
--   dirs      font directories, absolute, in order
--   remaps    { dir = as-path } of <remap-dir>s
--   files     the configuration files and directories read, in order
--   missing   paths looked for and not found (an include ignore_missing
--             names, say), which would change the configuration if created
--   errors    failures libfontconfig treats as fatal (a missing include
--             without ignore_missing, an unreadable or malformed file): it
--             then uses its built-in fallback configuration instead
--   warnings  invalid elements, which were skipped as fontconfig does
function M.load(opts)
	local L = setmetatable({
		getenv = opts.getenv,
		files = opts.files, cwd = opts.cwd,
		default_path = opts.default_path,
		seen = {},
		cfg = setmetatable({
			dirs = {}, remaps = {}, files = {}, missing = {}, errors = {}, warnings = {},
			_rules = { pattern = {}, font = {}, scan = {} },
			_accept_globs = {}, _reject_globs = {}, _accept_patterns = {}, _reject_patterns = {},
		}, Config),
	}, Loader)
	local found, tried = L:find(nil)
	if not found then
		return nil, "no fontconfig configuration file (looked for " .. table.concat(tried, ", ") .. ")"
	end
	L:parse(nil, true)
	return L.cfg
end

return M
