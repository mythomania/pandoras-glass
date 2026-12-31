-- Fontconfig's configuration (fonts-conf(5)) read without libfontconfig:
-- the font directories, <selectfont> and the <match target="pattern"> rules
-- (with <alias>), evaluated as fontconfig 2.18 does (fcxml.c, fccfg.c).
-- <match target="font"> and target="scan" rules are parsed but not run.
local path = require("path")
local utf8 = require("unicode.utf8")

local M = {}

-- XML ------------------------------------------------------------------

-- text: the character data directly inside the element.
--: Element = { name = String, attr = Map(String, String), kids = List(Element), text = String }

local ENTITIES = { lt = "<", gt = ">", amp = "&", quot = '"', apos = "'" }
--: is(ENTITIES, Map(String, String))

-- What &ref; stands for, or nil.
local function referred(ref)
	--: is(ref, String)
	--: returns(Optional(String))
	local code = nil
	if ref:find("^#x%x+$") then
		code = tonumber(ref:sub(3), 16)
	elseif ref:find("^#%d+$") then
		code = tonumber(ref:sub(2))
	end
	if not code then return ENTITIES[ref] end
	return code > 0 and code <= 0x10FFFF and utf8.encode_code_point(code) or nil
end

local function decode(s)
	--: is(s, String)
	if not s:find("&", 1, true) then return s end
	local wrong = nil
	local decoded = s:gsub("&([^;&%s]*)(;?)", function(ref, semicolon)
		if ref == "" or semicolon == "" then
			wrong = wrong or "stray '&'"
			return ""
		end
		local r = referred(ref)
		if not r then wrong = wrong or "unknown reference &" .. ref .. ";" end
		return r or ""
	end)
	if wrong then return nil, wrong end
	return decoded
end

-- Where the document type declaration that starts at i ends, or nil.
local function doctype_end(text, i)
	--: is(text, String)
	--: returns(Optional(Number))
	local depth = 0
	i = i + 9
	while i <= #text do
		local c = text:sub(i, i)
		if c == '"' or c == "'" then
			local close = text:find(c, i + 1, true)
			if not close then return nil end
			i = close
		elseif c == "[" then
			depth = depth + 1
		elseif c == "]" then
			depth = depth - 1
		elseif c == ">" and depth <= 0 then
			return i
		end
		i = i + 1
	end
	return nil
end

-- Parses an XML document into its root element. Returns nil plus a message
-- when it isn't well-formed.
function M.parse_xml(text)
	--: is(text, String)
	--: returns(Optional(Element), Optional(String))
	text = text:gsub("\r\n?", "\n")
	if text:sub(1, 3) == "\239\187\191" then text = text:sub(4) end
	local root = nil
	-- The elements around pos, and the pieces of the text of each.
	local open = {}
	--: is(open, List(Open))
	--: Open = { element = Element, texts = List(String) }
	-- pos: where what's being read starts; i: how far it has been.
	local pos, i = 1, 1
	local function fail(msg)
		local _, breaks = text:sub(1, pos):gsub("\n", "")
		return nil, ("line %d: %s"):format(breaks + 1, msg)
	end
	-- What pattern matches at i, which moves behind it, or nil.
	local function take(pattern)
		local first = i
		local _, last = text:find(pattern, first)
		if not last then return nil end
		i = last + 1
		return text:sub(first, last)
	end
	while pos <= #text do
		local inside = open[#open]
		local lt = text:find("<", pos, true) or #text + 1
		local c = text:sub(lt + 1, lt + 1)
		if lt > pos then
			local data, err = decode(text:sub(pos, lt - 1))
			if not data then return fail(err) end
			if inside then
				inside.texts[#inside.texts + 1] = data
			elseif data:find("%S") then
				return fail("text outside the root element")
			end
			if lt > #text then break end
		end
		pos, i = lt, lt + 1
		if c == "/" then
			i = lt + 2
			local tag = take("^[^%s>]+%s*>")
			local name = tag and tag:match("^[^%s>]+")
			if not name then return fail("malformed end tag") end
			if not inside or inside.element.name ~= name then return fail("mismatched </" .. name .. ">") end
			inside.element.text = table.concat(inside.texts)
			open[#open] = nil
		elseif c == "?" then
			local close = text:find("?>", lt + 2, true)
			if not close then return fail("unterminated processing instruction") end
			i = close + 2
		elseif text:sub(lt, lt + 3) == "<!--" then
			local close = text:find("-->", lt + 4, true)
			if not close then return fail("unterminated comment") end
			i = close + 3
		elseif text:sub(lt, lt + 8) == "<![CDATA[" then
			local close = text:find("]]>", lt + 9, true)
			if not close then return fail("unterminated CDATA section") end
			local data = text:sub(lt + 9, close - 1)
			if inside then
				inside.texts[#inside.texts + 1] = data
			elseif data:find("%S") then
				return fail("text outside the root element")
			end
			i = close + 3
		elseif text:sub(lt, lt + 8) == "<!DOCTYPE" then
			local close = doctype_end(text, lt)
			if not close then return fail("unterminated DOCTYPE") end
			i = close + 1
		else
			local name = take("^[%a_:][^%s/>]*")
			if not name then return fail("malformed tag") end
			local attr = {}
			local space = take("^%s*")
			local ending = take("^/?>")
			while not ending do
				local before = space ~= "" and take("^[^%s=/>]+%s*=%s*['\"]")
				local key = before and before:match("^[^%s=]+")
				if not (before and key) then return fail("malformed attribute in <" .. name .. ">") end
				local close = text:find(before:sub(-1), i, true)
				if not close then return fail("unterminated attribute value") end
				local value, err = decode((text:sub(i, close - 1):gsub("[\t\n]", " ")))
				if not value then return fail(err) end
				attr[key] = value
				i = close + 1
				space = take("^%s*")
				ending = take("^/?>")
			end
			if not inside and root then return fail("more than one root element") end
			local element = { name = name, attr = attr, kids = {}, text = "" }
			--: is(element, Element)
			if inside then
				inside.element.kids[#inside.element.kids + 1] = element
			else
				root = element
			end
			if ending == ">" then open[#open + 1] = { element = element, texts = {} } end
		end
		pos = i
	end
	local unclosed = open[#open]
	if unclosed then return fail("unclosed <" .. unclosed.element.name .. ">") end
	if not root then return fail("no root element") end
	return root
end

-- Values ---------------------------------------------------------------

--: Text = { discriminator = "string", text = String }
-- An integer or a double.
--: Num = { discriminator = "number", number = Number }
--: Truth = { discriminator = "boolean", truth = Boolean }
-- tags: lower case, each once.
--: Langset = { discriminator = "langset", tags = List(String) }
--: Matrix = { discriminator = "matrix", xx = Number, xy = Number, yx = Number, yy = Number }
-- nil is FcTypeVoid.
--: Value = OneOf(Text, Num, Truth, Langset, Matrix)

local function lower(s)
	--: is(s, String)
	--: returns(String)
	return (s:gsub("%u", string.lower))
end

local function text_value(s)
	--: is(s, String)
	--: returns(Text)
	return { discriminator = "string", text = s }
end
local function number_value(n)
	--: is(n, Number)
	--: returns(Num)
	return { discriminator = "number", number = n }
end
local function truth_value(b)
	--: is(b, Boolean)
	--: returns(Truth)
	return { discriminator = "boolean", truth = b }
end

local function langset(names)
	--: is(names, List(String))
	--: returns(Langset)
	local tags, seen = {}, {}
	for _, name in ipairs(names) do
		local tag = lower(name)
		if not seen[tag] then
			seen[tag] = true
			tags[#tags + 1] = tag
		end
	end
	return { discriminator = "langset", tags = tags }
end

local NO_LANGUAGES = langset({})
local IDENTITY = { discriminator = "matrix", xx = 1, xy = 0, yx = 0, yy = 1 }
--: is(IDENTITY, Matrix)

-- A langset from its name form ("ja", "en|fr").
local function langset_of(s)
	--: is(s, String)
	--: returns(Langset)
	local tags = {}
	for t in s:gmatch("[^|]+") do tags[#tags + 1] = t end
	return langset(tags)
end

-- FcLangContains: the same language, and the same territory or one of
-- them has none.
local function lang_contains(super, sub)
	--: is(super, String); is(sub, String)
	--: returns(Boolean)
	if super == sub then return true end
	if #super > #sub then return super:sub(1, #sub) == sub and super:sub(#sub + 1, #sub + 1) == "-" end
	return sub:sub(1, #super) == super and sub:sub(#super + 1, #super + 1) == "-"
end

-- Tags are lists of them.
local function tags_contain(tags, tag)
	--: is(tags, List(String))
	--: returns(Boolean)
	for _, t in ipairs(tags) do
		if lang_contains(t, tag) then return true end
	end
	return false
end

local function all_contained(a, b)
	--: is(b, List(String))
	--: returns(Boolean)
	for _, tag in ipairs(b) do
		if not tags_contain(a, tag) then return false end
	end
	return true
end

-- The tags of a that aren't in b.
local function without(a, b)
	--: is(a, List(String))
	--: is(b, List(String))
	--: returns(List(String))
	local drop, tags = {}, {}
	for _, t in ipairs(b) do drop[t] = true end
	for _, t in ipairs(a) do
		if not drop[t] then tags[#tags + 1] = t end
	end
	return tags
end

local function joined(a, b)
	--: is(a, List(String))
	--: is(b, List(String))
	--: returns(List(String))
	local tags = {}
	for _, t in ipairs(a) do tags[#tags + 1] = t end
	for _, t in ipairs(b) do tags[#tags + 1] = t end
	return tags
end

-- FcConfigPromote: v converted for use with other.
local function promote(v, other)
	--: is(v, Optional(Value))
	--: is(other, Optional(Value))
	--: returns(Optional(Value))
	local wanted = other and other.discriminator
	if not v then return wanted == "matrix" and IDENTITY or wanted == "langset" and NO_LANGUAGES or nil end
	return wanted == "langset" and v.discriminator == "string" and langset({ v.text }) or v
end

-- Case-insensitive comparison folds ASCII only; fontconfig also folds the
-- rest of Unicode by its case table.
local function fold(s, blanks)
	--: is(s, String)
	--: returns(String)
	s = lower(s)
	if blanks then s = s:gsub(" ", "") end
	return s
end

-- FcConfigCompareValue. op is a compare name: eq, not_eq, less, less_eq,
-- more, more_eq, contains, not_contains, or listing (FcOpListing: eq for
-- strings, contains otherwise).
local function compare(l, op, r, blanks)
	--: is(l, Optional(Value))
	--: is(r, Optional(Value))
	--: is(op, String); is(blanks, Boolean)
	--: returns(Boolean)
	if op == "not_eq" then return not compare(l, "eq", r, blanks) end
	if op == "not_contains" then return not compare(l, "contains", r, blanks) end
	l = promote(l, r)
	r = promote(r, l)
	local same = op == "eq" or op == "contains" or op == "listing"
	if not l or not r then return same and l == r end
	if l.discriminator == "number" and r.discriminator == "number" then
		local a, b = l.number, r.number
		if op == "less" then return a < b end
		if op == "less_eq" then return a <= b end
		if op == "more" then return a > b end
		if op == "more_eq" then return a >= b end
		return same and a == b
	elseif l.discriminator == "boolean" and r.discriminator == "boolean" then
		return (same or op == "less_eq" or op == "more_eq") and l.truth == r.truth
	elseif l.discriminator == "string" and r.discriminator == "string" then
		if op == "contains" then return lower(l.text):find(lower(r.text), 1, true) ~= nil end
		return same and fold(l.text, blanks) == fold(r.text, blanks)
	elseif l.discriminator == "matrix" and r.discriminator == "matrix" then
		return same and l.xx == r.xx and l.xy == r.xy and l.yx == r.yx and l.yy == r.yy
	elseif l.discriminator == "langset" and r.discriminator == "langset" then
		if op == "eq" then return #l.tags == #r.tags and #without(r.tags, l.tags) == 0 end
		return same and all_contained(l.tags, r.tags)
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
	--: is(v, Value)
	--: returns(Boolean)
	local want = OBJECT_TYPES[object]
	return not want or v.discriminator == want or (want == "langset" and v.discriminator == "string")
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
--: is(CONSTANTS, Map(String, Map(String, Number)))
for _, name in ipairs({ "antialias", "hinting", "verticallayout", "autohint", "globaladvance", "outline",
	"scalable", "minspace", "embolden", "embeddedbitmap", "decorative" }) do
	CONSTANTS[name] = { [name] = 1 }
end

-- Constants by name alone, for <patelt>, without the names that several
-- objects define.
local GLOBAL_CONSTANTS, ambiguous = {}, {}
for _, names in pairs(CONSTANTS) do
	for name, v in pairs(names) do
		if GLOBAL_CONSTANTS[name] then ambiguous[name] = true end
		GLOBAL_CONSTANTS[name] = v
	end
end
for name in pairs(ambiguous) do GLOBAL_CONSTANTS[name] = nil end

-- Expressions ----------------------------------------------------------

--: Binary = { op = String, left = Expr, right = Expr }
--: Unary = { op = String, operand = Expr }
--: Property = { object = String, target = String }
--: MatrixExpr = { xx = Expr, xy = Expr, yx = Expr, yy = Expr }
-- condition ? rest.choice.condition : rest.choice.rest
--: Choice = { condition = Expr, rest = Expr }
-- One of these, or none for a void value. constant: the name of one.
-- unsupported: a value this module doesn't model. list: what <prefer> and
-- its like hold, which is a value only where several can be.
--: Expr = { value = Optional(Value), property = Optional(Property), constant = Optional(String), matrix = Optional(MatrixExpr), choice = Optional(Choice), binary = Optional(Binary), unary = Optional(Unary), list = Optional(List(Expr)), unsupported = Optional(Boolean) }

-- What is substituted into: the values by object.
--: Bound = { value = Value, binding = String }
--: Pattern = Map(String, List(Bound))

local COMPARES = {
	eq = true, not_eq = true, less = true, less_eq = true, more = true, more_eq = true,
	contains = true, not_contains = true,
}

local function multiply(a, b)
	--: is(a, Matrix)
	--: is(b, Matrix)
	--: returns(Matrix)
	return { discriminator = "matrix", xx = a.xx * b.xx + a.xy * b.yx, xy = a.xx * b.xy + a.xy * b.yy,
		yx = a.yx * b.xx + a.yy * b.yx, yy = a.yx * b.xy + a.yy * b.yy }
end

-- What <plus> and its like make of two values.
local function combine(l, op, r)
	--: is(l, Optional(Value))
	--: is(r, Optional(Value))
	--: is(op, String)
	--: returns(Optional(Value))
	l = promote(l, r)
	r = promote(r, l)
	if not l or not r then return nil end
	if l.discriminator == "number" and r.discriminator == "number" then
		if op == "plus" then return number_value(l.number + r.number) end
		if op == "minus" then return number_value(l.number - r.number) end
		if op == "times" then return number_value(l.number * r.number) end
		if op == "divide" then return number_value(l.number / r.number) end
	elseif l.discriminator == "boolean" and r.discriminator == "boolean" then
		if op == "or" then return truth_value(l.truth or r.truth) end
		if op == "and" then return truth_value(l.truth and r.truth) end
	elseif l.discriminator == "string" and r.discriminator == "string" then
		if op == "plus" then return text_value(l.text .. r.text) end
	elseif l.discriminator == "matrix" and r.discriminator == "matrix" then
		if op == "times" then return multiply(l, r) end
	elseif l.discriminator == "langset" and r.discriminator == "langset" then
		if op == "plus" then return langset(joined(l.tags, r.tags)) end
		if op == "minus" then return langset(without(l.tags, r.tags)) end
	else
		return nil
	end
	return nil
end

-- The value of e for a property of p, object, or nil.
local function eval(p, object, e)
	--: is(p, Pattern)
	--: is(e, Expr)
	--: is(object, String)
	--: returns(Optional(Value))
	local property, matrix, choice, binary, unary = e.property, e.matrix, e.choice, e.binary, e.unary
	if e.value then return e.value end
	if property then
		local first = property.target ~= "font" and (p[property.object] or {})[1]
		return first and first.value or nil
	elseif e.constant then
		local n = (CONSTANTS[object] or {})[lower(e.constant)]
		return n and number_value(n)
	elseif matrix then
		local xx, xy = eval(p, object, matrix.xx), eval(p, object, matrix.xy)
		local yx, yy = eval(p, object, matrix.yx), eval(p, object, matrix.yy)
		if xx and xx.discriminator == "number" and xy and xy.discriminator == "number" and yx and yx.discriminator == "number"
			and yy and yy.discriminator == "number" then
			return { discriminator = "matrix", xx = xx.number, xy = xy.number, yx = yx.number, yy = yy.number }
		end
	elseif choice then
		local c, branches = eval(p, object, choice.condition), choice.rest.choice
		if c and c.discriminator == "boolean" and branches then
			return eval(p, object, c.truth and branches.condition or branches.rest)
		end
	elseif binary then
		local l, r = eval(p, object, binary.left), eval(p, object, binary.right)
		if COMPARES[binary.op] then return truth_value(compare(l, binary.op, r, false)) end
		return combine(l, binary.op, r)
	elseif unary then
		local v, op = eval(p, object, unary.operand), unary.op
		if not v then
			return nil
		elseif v.discriminator == "boolean" then
			return op == "not" and truth_value(not v.truth) or nil
		elseif v.discriminator == "number" then
			local n = v.number
			if op == "floor" then return number_value(math.floor(n)) end
			if op == "ceil" then return number_value(math.ceil(n)) end
			if op == "round" then return number_value(math.floor(n + 0.5)) end
			if op == "trunc" then return number_value(n >= 0 and math.floor(n) or -math.floor(-n)) end
		else
			return nil
		end
	end
	return nil
end

local function unsupported(e)
	--: is(e, Expr)
	--: returns(Boolean)
	if e.unsupported then return true end
	local matrix, choice, binary, unary = e.matrix, e.choice, e.binary, e.unary
	if matrix then
		return unsupported(matrix.xx) or unsupported(matrix.xy) or unsupported(matrix.yx) or unsupported(matrix.yy)
	end
	if choice then return unsupported(choice.condition) or unsupported(choice.rest) end
	if binary then return unsupported(binary.left) or unsupported(binary.right) end
	if unary then return unsupported(unary.operand) end
	for _, one in ipairs(e.list or {}) do
		if unsupported(one) then return true end
	end
	return false
end

-- Configuration elements -------------------------------------------------
-- Each element is handled after its children, from the items they pushed
-- (fontconfig's value stack, scoped to the parent element), and pushes at
-- most one item to its own parent.

-- kind: the target.
--: Test = { discriminator = "test", kind = String, qual = String, object = String, op = String, blanks = Boolean, exprs = List(Expr) }
--: Edit = { discriminator = "edit", object = String, mode = String, binding = String, exprs = List(Expr) }
--: Step = OneOf(Test, Edit)
--: Rule = List(Step)
-- <pattern> and <patelt>.
--: FontPattern = Map(String, List(Value))
-- expr: of an item that can stand in an expression. value: of one that a
-- <patelt> takes, unknown for a value this module doesn't model. family:
-- whether it's a <family>. choices: "prefer", "accept" or "default". known:
-- whether all of pattern is.
--: Item = { expr = Optional(Expr), value = Optional(Value), unknown = Optional(Boolean), family = Optional(Boolean), choices = Optional(String), glob = Optional(String), test = Optional(Test), edit = Optional(Edit), pattern = Optional(FontPattern), known = Optional(Boolean) }

-- FcNameBool: "true", "false", "dontcare", or nil when s isn't a boolean.
local function lex_bool(s)
	--: is(s, String)
	local s2 = lower(s:sub(1, 2))
	if s2:find("^[ty1]") or s2 == "on" then return "true" end
	if s2:find("^[fn0]") or s2 == "of" then return "false" end
	if s2:find("^[dx2]") or s2 == "or" then return "dontcare" end
	return nil
end

-- An attribute as FcConfigLexBool reads it: a missing or invalid value is false.
local function attr_bool(node, name)
	--: is(node, Element)
	--: returns(Boolean)
	local s = node.attr[name]
	local b = s and lex_bool(s)
	return b == "true" or b == "dontcare"
end

-- strtol with base 0, required to consume the whole string.
local function parse_int(s)
	--: is(s, String)
	--: returns(Optional(Number))
	local digits = s:gsub("^%s*[+-]?", "")
	local n = nil
	if digits:find("^0[xX]%x+$") then
		n = tonumber(digits:sub(3), 16)
	elseif digits:find("^0[0-7]*$") then
		n = tonumber(digits, 8)
	elseif digits:find("^[1-9]%d*$") then
		n = tonumber(digits)
	end
	return n and s:find("^%s*%-") and -n or n
end

local function is_nil(node) return attr_bool(node, "xsi:nil") end

-- The expressions of the items from the last back to the first one without
-- any, in the order of the items.
local function expressions(items)
	--: is(items, List(Item))
	--: returns(List(Expr))
	local list = {}
	--: is(list, List(Expr))
	for _, it in ipairs(items) do
		if it.expr then list[#list + 1] = it.expr else list = {} end
	end
	return list
end

-- What an element with several values holds. Those of a last <prefer> or its
-- like count one by one.
local function value_list(items)
	--: is(items, List(Item))
	--: returns(List(Expr))
	local list = expressions(items)
	local last = list[#list]
	if last and last.list then
		list[#list] = nil
		for _, e in ipairs(last.list) do list[#list + 1] = e end
	end
	return list
end

-- The expressions folded right to left by join; nil without any.
local function folded(exprs, join)
	--: is(exprs, List(Expr))
	--: is(join, Function({ Expr, Expr }, { Expr }))
	--: returns(Optional(Expr))
	local e = nil
	for i = #exprs, 1, -1 do
		local left = exprs[i]
		if left and e then e = join(left, e) else e = left end
	end
	return e
end

local QUALS = { any = true, all = true, first = true, not_first = true }
local MODES = {
	assign = true, assign_replace = true, prepend = true, prepend_first = true, append = true,
	append_last = true, delete = true, delete_all = true,
}
local BINDINGS = { weak = true, strong = true, same = true }
local TARGETS = { pattern = true, font = true, scan = true }

-- What is read from the file system.
--: Files = { read_file = Function({ String }, { Optional(String), Optional(String) }), list = Function({ String }, { Optional(List(path.DirectoryEntry)), Optional(String) }), find_file_type = Function({ String }, { Optional(String) }), realpath = Function({ String }, { Optional(String), Optional(String) }), is_link = Function({ String }, { Boolean }) }

local Config = {}
Config.__index = Config

-- What all the files are read into.
local Loader = {}
Loader.__index = Loader

-- One of the files. failed: whether an include in it did.
local Reading = {}
Reading.__index = Reading

--: Handler = Function({ Reading, Element, List(Item) }, { Optional(Item) })
local H = {}
--: is(H, Map(String, Handler))

-- Always nil, for a handler to return.
function Reading:warn(node, msg)
	--: is(node, Element)
	local warnings = self.loader.config.warnings
	warnings[#warnings + 1] = ("%s: <%s>: %s"):format(self.file, node.name, msg)
	return nil
end

-- The directories a <dir> or <remap-dir> names (_get_real_paths_from_prefix).
function Reading:prefixed(p, prefix)
	--: is(prefix, Optional(String))
	local loader = self.loader
	if prefix == "relative" then return { path.dirname(loader.files.realpath(self.file) or self.file) .. "/" .. p } end
	if prefix ~= "xdg" then return { p } end
	local home = loader:xdg_data_home() .. "/" .. p
	local out = { home }
	for _, d in ipairs(loader:xdg_data_dirs()) do
		local full = d .. "/" .. p
		if full ~= home then out[#out + 1] = full end
	end
	return out
end

local VOID = { expr = {} }
--: is(VOID, Item)
local UNKNOWN = { unknown = true, expr = { unsupported = true } }
--: is(UNKNOWN, Item)

local function value_item(v)
	--: is(v, Value)
	--: returns(Item)
	return { value = v, expr = { value = v } }
end
local function expr_item(e)
	--: is(e, Expr)
	--: returns(Item)
	return { expr = e }
end

H.string = function(_, node) return is_nil(node) and VOID or value_item(text_value(node.text)) end
H.const = function(_, node)
	if is_nil(node) then return VOID end
	local n = GLOBAL_CONSTANTS[lower(node.text)]
	return { value = n and number_value(n), expr = { constant = node.text } }
end
H.glob = function(_, node) return is_nil(node) and VOID or { glob = node.text } end
H.family = function(_, node) return { family = true, expr = { value = text_value(node.text) } } end

H.int = function(reading, node)
	if is_nil(node) then return VOID end
	local n = parse_int(node.text)
	if not n then return reading:warn(node, "not a valid integer: " .. node.text) end
	return value_item(number_value(n))
end

H.double = function(reading, node)
	if is_nil(node) then return VOID end
	local n = not node.text:find("%s$") and tonumber(node.text)
	if not n then return reading:warn(node, "not a valid double: " .. node.text) end
	return value_item(number_value(n))
end

H.bool = function(_, node)
	if is_nil(node) then return VOID end
	local b = lex_bool(node.text)
	return b == "dontcare" and UNKNOWN or value_item(truth_value(b == "true"))
end

H.name = function(reading, node)
	local target = node.attr.target or "default"
	if target ~= "pattern" and target ~= "font" and target ~= "default" then
		return reading:warn(node, "invalid name target " .. target)
	end
	return expr_item({ property = { object = node.text, target = target } })
end

H.matrix = function(reading, node, items)
	if #items ~= 4 then return reading:warn(node, "a matrix needs four values") end
	local list = expressions(items)
	local xx, xy, yx, yy = list[1], list[2], list[3], list[4]
	if not (xx and xy and yx and yy) then return reading:warn(node, "invalid matrix element") end
	return expr_item({ matrix = { xx = xx, xy = xy, yx = yx, yy = yy } })
end

H.langset = function(_, node, items)
	if is_nil(node) then return nil end
	local tags = {}
	for _, it in ipairs(items) do
		tags[#tags + 1] = it.value and it.value.discriminator == "string" and it.value.text or nil
	end
	return #tags > 0 and value_item(langset(tags)) or nil
end

H.charset = function() return UNKNOWN end
H.range = H.charset

for _, op in ipairs({ "or", "and", "eq", "not_eq", "less", "less_eq", "more", "more_eq", "contains",
	"not_contains", "plus", "minus", "times", "divide" }) do
	H[op] = function(_, _, items)
		local e = folded(expressions(items), function(left, right)
			return { binary = { op = op, left = left, right = right } }
		end)
		return e and expr_item(e)
	end
end
H["if"] = function(_, _, items)
	local e = folded(expressions(items), function(condition, rest)
		return { choice = { condition = condition, rest = rest } }
	end)
	return e and expr_item(e)
end
for _, op in ipairs({ "not", "floor", "ceil", "round", "trunc" }) do
	H[op] = function(_, _, items)
		local last = items[#items]
		return last and last.expr and expr_item({ unary = { op = op, operand = last.expr } })
	end
end

for _, choices in ipairs({ "prefer", "accept", "default" }) do
	H[choices] = function(reading, node, items)
		local list = {}
		--: is(list, List(Expr))
		for _, it in ipairs(items) do
			if it.family and it.expr then list[#list + 1] = it.expr else reading:warn(node, "non-family") end
		end
		if #list == 0 then return nil end
		return { choices = choices, expr = #list == 1 and list[1] or { list = list } }
	end
end

H.test = function(reading, node, items)
	local a, object = node.attr, node.attr.name
	local kind = a.target or "default"
	if kind ~= "default" and not TARGETS[kind] then return reading:warn(node, "invalid test target " .. kind) end
	local qual = a.qual or "any"
	if not QUALS[qual] then return reading:warn(node, "invalid test qual " .. qual) end
	if not object then return reading:warn(node, "missing test name") end
	local op = a.compare or "eq"
	if not COMPARES[op] then return reading:warn(node, "invalid test compare " .. op) end
	local exprs = value_list(items)
	if #exprs == 0 then return reading:warn(node, "missing test expression") end
	return { test = { discriminator = "test", kind = kind, qual = qual, object = object, op = op,
		blanks = attr_bool(node, "ignore-blanks"), exprs = exprs } }
end

H.edit = function(reading, node, items)
	local a, object = node.attr, node.attr.name
	if not object then return reading:warn(node, "missing edit name") end
	local mode = a.mode or "assign"
	if not MODES[mode] then return reading:warn(node, "invalid edit mode " .. mode) end
	local binding = a.binding or "weak"
	if not BINDINGS[binding] then return reading:warn(node, "invalid binding " .. binding) end
	local deletes = mode == "delete" or mode == "delete_all"
	return { edit = { discriminator = "edit", object = object, mode = mode, binding = binding,
		exprs = deletes and {} or value_list(items) } }
end

-- Adds a rule for patterns, unless it has something that isn't modeled.
function Loader:add_rule(rule)
	--: is(rule, Rule)
	--: returns()
	for _, step in ipairs(rule) do
		for _, e in ipairs(step.exprs) do
			if unsupported(e) then return end
		end
	end
	local rules = self.config.rules
	rules[#rules + 1] = rule
end

H.match = function(reading, node, items)
	local kind = node.attr.target or "pattern"
	if not TARGETS[kind] then return reading:warn(node, "invalid match target " .. kind) end
	local rule = {}
	--: is(rule, Rule)
	for _, it in ipairs(items) do
		local test, edit = it.test, it.edit
		if test then
			if test.kind == "default" then test.kind = kind end
			rule[#rule + 1] = test
		elseif edit then
			rule[#rule + 1] = edit
		end
	end
	if kind == "pattern" and #rule > 0 then reading.loader:add_rule(rule) end
	return nil
end

-- An <alias> is the rule: its <test>s, family eq (ignoring blanks) the
-- alias's family, then prepend <prefer>, append <accept> and append_last
-- <default> to the family list.
H.alias = function(reading, node, items)
	local binding = node.attr.binding or "weak"
	if not BINDINGS[binding] then return reading:warn(node, "invalid binding " .. binding) end
	local families, choices, rule = {}, {}, {}
	--: is(families, List(Expr))
	--: is(choices, Map(String, Expr))
	--: is(rule, Rule)
	for _, it in ipairs(items) do
		local test = it.test
		if it.family then
			families[#families + 1] = it.expr
		elseif it.choices then
			choices[it.choices] = choices[it.choices] or it.expr
		elseif test then
			if test.kind == "default" then test.kind = "pattern" end
			rule[#rule + 1] = test
		end
	end
	if #families == 0 then return reading:warn(node, "missing family in alias") end
	rule[#rule + 1] = { discriminator = "test", kind = "pattern", qual = "any", object = "family", op = "eq", blanks = true,
		exprs = families }
	local tests = #rule
	for _, k in ipairs({ { of = "prefer", mode = "prepend" }, { of = "accept", mode = "append" },
		{ of = "default", mode = "append_last" } }) do
		local e = choices[k.of]
		if e then
			rule[#rule + 1] = { discriminator = "edit", object = "family", mode = k.mode, binding = binding, exprs = e.list or { e } }
		end
	end
	if #rule > tests then reading.loader:add_rule(rule) end
	return nil
end

-- FcPopValue: <patelt> takes the values from the last back to the first
-- one that isn't a value.
H.patelt = function(reading, node, items)
	local name = node.attr.name
	if not name then return reading:warn(node, "missing pattern element name") end
	local values, known = {}, true
	--: is(values, List(Value))
	for _, it in ipairs(items) do
		if it.value then
			values[#values + 1] = it.value
		else
			values, known = {}, not it.unknown
		end
	end
	return { pattern = { [name] = values }, known = known }
end

H.pattern = function(_, _, items)
	local pattern, known = {}, true
	--: is(pattern, FontPattern)
	for _, it in ipairs(items) do
		if it.pattern then
			known = known and it.known or false
			for object, values in pairs(it.pattern) do
				local all = pattern[object] or {}
				for _, v in ipairs(values) do all[#all + 1] = v end
				pattern[object] = all
			end
		end
	end
	return { pattern = pattern, known = known }
end

--: Selection = { globs = List(String), patterns = List(FontPattern) }
local function select_fonts(reading, items, selection)
	--: is(reading, Reading)
	--: is(items, List(Item))
	--: is(selection, Selection)
	for _, it in ipairs(items) do
		if it.glob then
			selection.globs[#selection.globs + 1] = reading.loader:filename(it.glob, true)
		elseif it.pattern and it.known then
			selection.patterns[#selection.patterns + 1] = it.pattern
		end
	end
	return nil
end
H.acceptfont = function(reading, _, items) return select_fonts(reading, items, reading.loader.config.accepted) end
H.rejectfont = function(reading, _, items) return select_fonts(reading, items, reading.loader.config.rejected) end

H.dir = function(reading, node)
	if node.text == "" then return reading:warn(node, "empty font directory name ignored") end
	for _, d in ipairs(reading:prefixed(node.text, node.attr.prefix)) do reading.loader:add_dir(d, nil) end
	return nil
end

H["remap-dir"] = function(reading, node)
	if node.text == "" then return reading:warn(node, "empty font directory name ignored") end
	local as = node.attr["as-path"]
	if not as then return reading:warn(node, "missing as-path in remap-dir") end
	for _, d in ipairs(reading:prefixed(node.text, node.attr.prefix)) do reading.loader:add_dir(d, as) end
	return nil
end

H["reset-dirs"] = function(reading)
	reading.loader.config.dirs = {}
	reading.loader.config.remaps = {}
	return nil
end

H.include = function(reading, node)
	local name = node.text
	if node.attr.prefix == "xdg" then name = reading.loader:xdg_config_home() .. "/" .. name end
	if not reading.loader:parse(name, not attr_bool(node, "ignore_missing")) then reading.failed = true end
	return nil
end

function Reading:run(node)
	--: is(node, Element)
	--: returns(Optional(Item))
	local items = {}
	--: is(items, List(Item))
	for _, kid in ipairs(node.kids) do items[#items + 1] = self:run(kid) end
	local handler = H[node.name]
	return handler and handler(self, node, items)
end

-- Loading --------------------------------------------------------------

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
	for entry in env:gmatch("[^:]+") do
		local d = entry:gsub("(.)/+$", "%1")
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
	--: is(p, String)
	--: is(keep_relative, Optional(Boolean))
	--: returns(Optional(String))
	if p:sub(1, 1) == "~" then
		local home = self:home()
		if not home then return nil end
		p = home .. p:sub(2)
	end
	if path.is_absolute(p) then return path.normalize(p) end
	-- There is no working directory when it was removed; no relative name is found then.
	if keep_relative or not self.cwd then return p end
	return path.normalize(self.cwd .. "/" .. p)
end

-- A directory named again moves to the end, as FcStrSetAddFilenamePairWithSalt does.
function Loader:add_dir(name, as)
	--: is(as, Optional(String))
	--: returns()
	local dir = self:filename(name)
	if not dir then return end
	local config, dirs = self.config, {}
	for _, d in ipairs(config.dirs) do
		if d ~= dir then dirs[#dirs + 1] = d end
	end
	dirs[#dirs + 1] = dir
	config.dirs = dirs
	config.remaps[dir] = as
end

-- FcConfigGetFilename: the file name refers to, "" to the main one, searched
-- for in $FONTCONFIG_PATH and the default path when relative; or nil. Also
-- returns the paths tried in vain.
function Loader:find(name)
	--: is(name, String)
	--: returns(Optional(String), List(String))
	if name == "" then name = self.getenv("FONTCONFIG_FILE") or "fonts.conf" end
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
		-- An empty entry is the root; one after a last colon doesn't count.
		for dir in ((self.getenv("FONTCONFIG_PATH") or ""):gsub("([^:])$", "%1:")):gmatch("([^:]*):") do
			candidates[#candidates + 1] = at(dir, name)
		end
		candidates[#candidates + 1] = at(self.default_path, name)
	end
	local missing = {}
	for _, c in ipairs(candidates) do
		if self.files.find_file_type(c) then return c, missing end
		missing[#missing + 1] = c
	end
	return nil, missing
end

-- Takes note of a failure. Returns whether it can be ignored.
function Loader:fail(msg, complain)
	--: is(msg, String)
	--: is(complain, Boolean)
	--: returns(Boolean)
	local errors = self.config.errors
	if complain then errors[#errors + 1] = msg end
	return not complain
end

-- _FcConfigParse: loads a file or a directory of [0-9]*.conf files, each
-- at most once. Returns false on a failure when complain is set.
function Loader:parse(name, complain)
	--: is(name, String); is(complain, Boolean)
	--: returns(Boolean)
	local config, files = self.config, self.files
	local filename, missing = self:find(name)
	for _, c in ipairs(missing) do config.missing[#config.missing + 1] = c end
	if not filename then
		return self:fail(("cannot load config file %q: file not found"):format(name), complain)
	end
	local real = files.realpath(filename) or filename
	if self.seen[real] then return true end
	self.seen[real] = true
	config.files[#config.files + 1] = filename
	if files.find_file_type(real) == "dir" then
		-- Fontconfig lists a directory under the name it was found by, a link in its last component resolved.
		return self:parse_dir(files.is_link(filename) and real or filename, complain)
	end
	local text, unreadable = files.read_file(real)
	if not text then return self:fail(filename .. ": " .. tostring(unreadable), complain) end
	local root, malformed = M.parse_xml(text)
	if not root then return self:fail(filename .. ": " .. tostring(malformed), complain) end
	local reading = setmetatable({ loader = self, file = filename, failed = false }, Reading)
	reading:run(root)
	return not (reading.failed and complain)
end

function Loader:parse_dir(dir, complain)
	--: is(dir, String)
	--: is(complain, Boolean)
	--: returns(Boolean)
	local entries, err = self.files.list(dir)
	if not entries then return self:fail(tostring(err), complain) end
	local names = {}
	for _, e in ipairs(entries) do
		if e.name:find("^%d.*%.conf$") then names[#names + 1] = e.name end
	end
	table.sort(names)
	for _, n in ipairs(names) do
		if not self:parse(dir .. "/" .. n, complain) then return false end
	end
	return true
end

-- Patterns -------------------------------------------------------------

-- What a pattern from outside has for an object: a value or a list of them;
-- those of lang are language tags, "a|b" for a set.
--: Plain = OneOf(String, Number, Boolean)
--: Given = Map(String, OneOf(String, Number, Boolean, List(String)))

local function import_value(object, v)
	--: is(v, Plain)
	--: is(object, String)
	--: returns(Value)
	if type(v) == "string" then return object == "lang" and langset_of(v) or text_value(v) end
	if type(v) == "number" then return number_value(v) end
	return truth_value(v)
end

local function import(given)
	--: is(given, Given)
	--: returns(Pattern)
	local p = {}
	--: is(p, Pattern)
	for object, vs in pairs(given) do
		local list = {}
		--: is(list, List(Bound))
		if type(vs) == "table" then
			for i, v in ipairs(vs) do list[i] = { value = import_value(object, v), binding = "strong" } end
		else
			list[1] = { value = import_value(object, vs), binding = "strong" }
		end
		if #list > 0 then p[object] = list end
	end
	return p
end

--: Exported = OneOf(String, Number, Boolean, Matrix)
local function export_value(v)
	--: is(v, Value)
	--: returns(Exported)
	if v.discriminator == "string" then return v.text end
	if v.discriminator == "number" then return v.number end
	if v.discriminator == "boolean" then return v.truth end
	if v.discriminator == "langset" then return table.concat(v.tags, "|") end
	return v
end

local function index_of(list, one)
	--: is(list, List(Bound))
	--: returns(Optional(Number))
	for i, n in ipairs(list) do
		if n == one then return i end
	end
	return nil
end

-- FcConfigAdd: inserts values from index at on. "same": the binding that
-- stands for. Returns whether it did: it adds nothing when a value doesn't
-- suit the object.
local function insert(list, at, values, object, same)
	--: is(list, List(Bound))
	--: is(values, List(Bound))
	--: returns(Boolean)
	for _, n in ipairs(values) do
		if not valid_type(object, n.value) then return false end
	end
	for i, n in ipairs(values) do
		if n.binding == "same" then n.binding = same end
		table.insert(list, at + i - 1, n)
	end
	return #values > 0
end

-- FcConfigValues: the edit's values with void ones dropped.
local function edit_values(p, edit)
	--: is(p, Pattern)
	--: is(edit, Edit)
	--: returns(List(Bound))
	local out = {}
	--: is(out, List(Bound))
	for _, e in ipairs(edit.exprs) do
		local v = eval(p, edit.object, e)
		if v then out[#out + 1] = { value = v, binding = edit.binding } end
	end
	return out
end

local function family_has(values, wanted, blanks)
	--: is(values, List(Bound))
	--: is(wanted, Optional(Value))
	--: returns(Boolean)
	if not wanted or wanted.discriminator ~= "string" then return false end
	local s = fold(wanted.text, blanks)
	for _, n in ipairs(values) do
		if n.value.discriminator == "string" and fold(n.value.text, blanks) == s then return true end
	end
	return false
end

-- The first of the values that a test of one value matches, or nil; found:
-- what the values tested before gave.
local function match_value(t, values, wanted, found)
	--: is(t, Test)
	--: is(values, List(Bound))
	--: is(wanted, Optional(Value))
	--: is(found, Optional(Bound))
	--: returns(Optional(Bound))
	-- fontconfig consults its family table first, which decides these.
	if t.object == "family" then
		if t.op == "eq" and not family_has(values, wanted, t.blanks) then return nil end
		if t.op == "not_eq" and t.qual == "all" then
			return not family_has(values, wanted, t.blanks) and values[1] or nil
		end
	end
	for _, n in ipairs(values) do
		if compare(n.value, t.op, wanted, t.blanks) then
			found = found or n
			if t.qual ~= "all" then break end
		elseif t.qual == "all" then
			return nil
		end
	end
	return found
end

-- FcConfigMatchValueList: the value of the list the test matches, or nil.
local function match_values(p, t, values)
	--: is(p, Pattern)
	--: is(t, Test)
	--: returns(Optional(Bound))
	local found = nil
	for _, e in ipairs(t.exprs) do found = match_value(t, values, eval(p, t.object, e), found) end
	return found
end

-- An edit of a property that has none or whose tested value is gone.
local function edit_all(p, edit, values)
	--: is(p, Pattern)
	--: is(edit, Edit)
	--: is(values, List(Bound))
	--: returns()
	local mode, object = edit.mode, edit.object
	local list = (mode == "prepend" or mode == "prepend_first" or mode == "append" or mode == "append_last")
		and p[object] or {}
	insert(list, (mode == "prepend" or mode == "prepend_first") and 1 or #list + 1, values, object, "weak")
	p[object] = #list > 0 and list or nil
end

-- One rule of FcConfigSubstituteWithPat for kind "pattern".
local function apply(p, rule)
	--: is(p, Pattern)
	--: is(rule, Rule)
	--: returns()
	-- The value of each object that its first test matched. fontconfig's
	-- behavior is undefined for one that a delete took away; it counts as
	-- none.
	local matched = {}
	--: is(matched, Map(String, Bound))
	for _, step in ipairs(rule) do
		local object = step.object
		local list = p[object]
		if step.discriminator == "test" then
			if list then
				local found = match_values(p, step, list)
				if step.kind == "pattern" then matched[object] = matched[object] or found end
				if not found or (step.qual == "first" and found ~= list[1])
					or (step.qual == "not_first" and found == list[1]) then
					return
				end
			elseif step.qual == "all" then
				matched[object] = nil
			else
				return
			end
		else
			local values, mode, at = edit_values(p, step), step.mode, nil
			local position = matched[object]
			if list and position then at = index_of(list, position) end
			local same = position and position.binding or "weak"
			if list and at and mode == "assign" then
				matched[object] = insert(list, at + 1, values, object, same) and values[1] or nil
				table.remove(list, at)
			elseif list and at and mode == "prepend" then
				insert(list, at, values, object, same)
			elseif list and at and mode == "append" then
				insert(list, at + 1, values, object, same)
			elseif list and at and mode == "delete" then
				table.remove(list, at)
				matched[object] = nil
			else
				edit_all(p, step, values)
				if mode == "assign" or mode == "assign_replace" then matched[object] = nil end
			end
			if list and #list == 0 then p[object] = nil end
		end
	end
end

-- Configuration --------------------------------------------------------

-- Runs the <match target="pattern"> rules and aliases, in configuration
-- order, over a copy of pattern ({ object = value or list of values };
-- lang values are language tags, "a|b" for a set). Returns the resulting
-- pattern (lists of values; lang as tags) and the binding of each value
-- ({ object = { "strong" | "weak", ... } }; the given values are strong).
-- Unlike FcConfigSubstitute it doesn't append the locale's languages to
-- lang or set prgname: the caller puts those in the pattern.
function Config:substitute(pattern)
	--: is(pattern, Given)
	--: returns(Map(String, List(Exported)), Map(String, List(String)))
	local p = import(pattern)
	for _, rule in ipairs(self.rules) do apply(p, rule) end
	local out, bindings = {}, {}
	--: is(out, Map(String, List(Exported)))
	--: is(bindings, Map(String, List(String)))
	for object, list in pairs(p) do
		local vs, bs = {}, {}
		for i, n in ipairs(list) do vs[i], bs[i] = export_value(n.value), n.binding end
		out[object], bindings[object] = vs, bs
	end
	return out, bindings
end

-- Whether glob from gi on matches s from si on.
local function glob_match(glob, s, gi, si)
	--: is(glob, String)
	--: is(s, String)
	--: is(gi, Number); is(si, Number)
	--: returns(Boolean)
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
	--: is(globs, List(String))
	--: returns(Boolean)
	for _, g in ipairs(globs) do
		if glob_match(g, s, 1, 1) then return true end
	end
	return false
end

-- FcConfigAcceptFilename: whether the <selectfont> globs admit a font
-- file or directory path. An <acceptfont> glob overrides a <rejectfont> one.
function Config:accept_filename(file)
	return any_glob(self.accepted.globs, file) or not any_glob(self.rejected.globs, file)
end

local function any_listed(values, wanted)
	--: is(values, List(Bound))
	--: returns(Boolean)
	for _, n in ipairs(values) do
		if compare(n.value, "listing", wanted, true) then return true end
	end
	return false
end

-- FcListPatternMatchAny: every value of every element of pattern is matched
-- by some value of the font's element.
local function pattern_matches(pattern, font)
	--: is(pattern, FontPattern)
	--: is(font, Pattern)
	--: returns(Boolean)
	for object, wanted in pairs(pattern) do
		if object ~= "namelang" then
			local values = font[object]
			if not values then return false end
			for _, v in ipairs(wanted) do
				if not any_listed(values, v) then return false end
			end
		end
	end
	return true
end

local function any_pattern(patterns, font)
	--: is(patterns, List(FontPattern))
	--: returns(Boolean)
	for _, pattern in ipairs(patterns) do
		if pattern_matches(pattern, font) then return true end
	end
	return false
end

-- Whether <selectfont> admits a font: props.file by the globs, then props
-- by the patterns (values as for substitute). Within each, an
-- <acceptfont> overrides a <rejectfont>.
function Config:accept(props)
	--: is(props, Given)
	--: returns(Boolean)
	if type(props.file) == "string" and not self:accept_filename(props.file) then return false end
	local font = import(props)
	return any_pattern(self.accepted.patterns, font) or not any_pattern(self.rejected.patterns, font)
end

-- Loads the configuration as libfontconfig finds it: $FONTCONFIG_FILE,
-- else fonts.conf; a relative name is looked for in $FONTCONFIG_PATH's
-- directories, then default_path. opts: getenv(name); files: linux.files'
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
	--: Options = { getenv = Function({ String }, { Optional(String) }), files = Files, cwd = Optional(String), default_path = String }
	--: is(opts, Options)
	-- rules: those for patterns.
	local rules, accepted, rejected = {}, { globs = {}, patterns = {} }, { globs = {}, patterns = {} }
	--: is(rules, List(Rule))
	--: is(accepted, Selection)
	--: is(rejected, Selection)
	local config = setmetatable({
		dirs = {}, remaps = {}, files = {}, missing = {}, errors = {}, warnings = {},
		rules = rules, accepted = accepted, rejected = rejected,
	}, Config)
	local loader = setmetatable({
		getenv = opts.getenv, files = opts.files, cwd = opts.cwd, default_path = opts.default_path,
		seen = {}, config = config,
	}, Loader)
	local found, missing = loader:find("")
	if not found then
		return nil, "no fontconfig configuration file (looked for " .. table.concat(missing, ", ") .. ")"
	end
	loader:parse("", true)
	return config
end

return M
