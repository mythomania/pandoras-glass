-- Formulas in TeX, as LaTeX, pandoc and KaTeX have them, as a MathML tree.
--
--   tex.read(source, is_display) -> the <math> Element, or nil and what in it isn't known, as "\\foo". is_display: whether it stands alone
--
-- The spaces are TeX's: each part is an atom of a class, and between two classes there is a space (The TeXbook, chapter 18). MathML's come from its operator dictionary instead, so that an operator says its
-- spaces where those are others.
local letters = require("pages.formulas.letters")
local operators = require("pages.formulas.operators")
local symbols = require("pages.formulas.symbols")
local trees = require("pages.tree")
local utf8 = require("unicode.utf8")

--: local Element = trees.Element

local M = {}

-- How deep groups may be in each other.
local DEEPEST = 60

-- class: "ord", "op", "bin", "rel", "open", "close", "punct", "inner", "middle", or "space", which is none. core: the <mo> whose spaces are those of the atom. limits: "movable": above and below if the formula stands
-- alone; "always"; "never".
--: Atom = { class = String, node = Element, core = Optional(Element), limits = String }
-- What an operator is to be, if the dictionary has it otherwise. left, right: in eighteenths of an em.
--: Wanted = { left = Number, right = Number, form = Optional(String), is_stretchy = Boolean, is_movable = Boolean }
-- style: 0: display, 1: text, 2: script, 3: a script in a script. variant: how letters are written; a value of mathvariant.
--: State = { style = Number, variant = Optional(String) }
-- read: atoms up to a token that ends a group, which isn't read: the one that is given, or any of ENDS; nil: a single atom without scripts.
--: Parser = { source = String, at = Number, deep = Number, wanted = Map(Element, Wanted), problem = Optional(String), read = Function({ Parser, State, Optional(String) }, { List(Atom) }) }
--: Command = Function({ Parser, State }, { Atom })

-- Nothing more is read after the first problem.
local function fail(p, why)
	--: is(p, Parser); is(why, String)
	if not p.problem then p.problem = why end
	p.at = #p.source + 1
end

-- Reading ------------------------------------------------------------------------------

local function skip(p)
	--: is(p, Parser)
	while true do
		local after = p.source:match("^%s+()", p.at) or p.source:match("^%%[^\n]*\n?()", p.at)
		if not after then return end
		p.at = after
	end
end

-- The next command, as "\\foo" or "\\,", or letter, and where it ends; nil at the end.
local function peek(p)
	--: is(p, Parser)
	skip(p)
	local source, at = p.source, p.at
	local name, after = source:match("^(\\%a+)()", at)
	if not name then name, after = source:match("^(\\?[^\128-\191][\128-\191]*)()", at) end
	return name, after or at
end
--: is_function(peek, { Parser }, { Optional(String), Number })

local function next_is(p, text)
	--: is(p, Parser); is(text, String)
	local token, after = peek(p)
	if token ~= text then return false end
	p.at = after
	return true
end
--: is_function(next_is, { Parser, String }, { Boolean })

-- The source between braces, or a single token.
local function raw(p, what)
	--: is(p, Parser); is(what, String)
	local token, after = peek(p)
	if not token then
		fail(p, what .. " without what belongs to it")
		return ""
	end
	if token ~= "{" then
		p.at = after
		return token
	end
	local deep, at = 1, after
	while true do
		local place = p.source:find("[\\{}]", at)
		if not place then
			fail(p, "a { without }")
			return ""
		end
		local one = p.source:sub(place, place)
		at = place + (one == "\\" and 2 or 1)
		if one == "{" then deep = deep + 1 elseif one == "}" then deep = deep - 1 end
		if deep == 0 then
			p.at = at
			return p.source:sub(after, place - 1)
		end
	end
end
--: is_function(raw, { Parser, String }, { String })

-- What is between brackets, or nil.
local function raw_option(p)
	--: is(p, Parser)
	if peek(p) ~= "[" then return nil end
	local text, after = p.source:match("^%[([^%]]*)%]()", p.at)
	if text and after then p.at = after end
	return text
end
--: is_function(raw_option, { Parser }, { Optional(String) })

-- Building ------------------------------------------------------------------------------

local function new(name, attributes)
	--: is(name, String); is(attributes, Optional(Map(String, String)))
	return trees.element(name, attributes or {}, -1, "math")
end
--: is_function(new, { String, Optional(Map(String, String)) }, { Element })

local function token(name, text, attributes)
	--: is(name, String); is(text, String); is(attributes, Optional(Map(String, String)))
	local element = new(name, attributes)
	trees.add(element, trees.text(text))
	return element
end
--: is_function(token, { String, String, Optional(Map(String, String)) }, { Element })

local function around(name, attributes, nodes)
	--: is(name, String); is(attributes, Optional(Map(String, String))); is(nodes, List(Element))
	local element = new(name, attributes)
	for _, one in ipairs(nodes) do trees.add(element, one) end
	return element
end
--: is_function(around, { String, Optional(Map(String, String)), List(Element) }, { Element })

local function row_of(nodes)
	--: is(nodes, List(Element))
	local first = nodes[1]
	if first and #nodes == 1 then return first end
	return around("mrow", nil, nodes)
end
--: is_function(row_of, { List(Element) }, { Element })

local function em(value) return (("%.4f"):format(value):gsub("0+$", ""):gsub("%.$", "")) .. "em" end
--: is_function(em, { Number }, { String })
local function space(width)
	--: is(width, Number)
	return new("mspace", { width = em(width) })
end
--: is_function(space, { Number }, { Element })

local function new_atom(class, node, core, limits)
	--: is(class, String); is(node, Element); is(core, Optional(Element)); is(limits, Optional(String))
	return { class = class, node = node, core = core, limits = limits or "never" }
end
--: is_function(new_atom, { String, Element, Optional(Element), Optional(String) }, { Atom })

local function operator(p, class, text, form)
	--: is(p, Parser); is(class, String); is(text, String); is(form, Optional(String))
	local element = token("mo", text)
	p.wanted[element] = { left = 0, right = 0, form = form, is_stretchy = false, is_movable = false }
	return new_atom(class, element, element, nil)
end
--: is_function(operator, { Parser, String, String, Optional(String) }, { Atom })

-- An operator that is as large as what is beside it, or as its element says.
local function stretching(p, class, text, form)
	--: is(p, Parser); is(class, String); is(text, String); is(form, Optional(String))
	local atom = operator(p, class, text, form)
	local wanted = p.wanted[atom.node]
	if wanted then wanted.is_stretchy = true end
	return atom
end
--: is_function(stretching, { Parser, String, String, Optional(String) }, { Atom })

-- The TeXbook, chapter 18: the space after an atom of the first class before one of the second, in eighteenths of an em. Below 0: none in scripts.
local GAPS = {
	ord = { op = 3, bin = -4, rel = -5, inner = -3 }, op = { ord = 3, op = 3, rel = -5, inner = -3 }, bin = { ord = -4, op = -4, open = -4, inner = -4 }, rel = { ord = -5, op = -5, open = -5, inner = -5 }, open = {},
	close = { op = 3, bin = -4, rel = -5, inner = -3 }, punct = { ord = -3, op = -3, rel = -3, open = -3, close = -3, punct = -3, inner = -3 }, inner = { ord = -3, op = 3, bin = -4, rel = -5, open = -3, punct = -3, inner = -3 },
}
--: is(GAPS, Map(String, Map(String, Number)))
-- What takes an operator with two sides for one with one side, if it is before it, or after it.
local OPENS, CLOSES = { bin = true, op = true, rel = true, open = true, punct = true, middle = true }, { rel = true, close = true, punct = true, middle = true }
--: is(OPENS, Set(String)); is(CLOSES, Set(String))

-- Atoms beside each other with the spaces between them. before: the class of what is before the first, or nil.
local function spaced(p, state, atoms, before)
	--: is(p, Parser); is(state, State); is(atoms, List(Atom)); is(before, Optional(String))
	local last = nil
	--: is(last, Optional(Atom))
	for _, atom in ipairs(atoms) do
		if atom.class ~= "space" then
			local class = last and last.class or before
			if atom.class == "bin" and (not class or OPENS[class]) then atom.class = "ord" end
			if last and last.class == "bin" and CLOSES[atom.class] then last.class = "ord" end
			last = atom
		end
	end
	if last and last.class == "bin" then last.class = "ord" end
	last = nil
	local out = {}
	--: is(out, List(Element))
	for _, atom in ipairs(atoms) do
		if atom.class ~= "space" then
			local left, right = last and last.class or before, atom.class
			if left == "middle" then left = "open" end
			if right == "middle" then right = "close" end
			local gaps = left and GAPS[left]
			local gap = gaps and gaps[right] or 0
			if gap < 0 then gap = state.style >= 2 and 0 or -gap end
			local a, b = last and last.core and p.wanted[last.core], atom.core and p.wanted[atom.core]
			if gap > 0 then
				if b and (not a or right == "rel" or right == "bin") then b.left = gap
				elseif a then a.right = gap
				else out[#out + 1] = space(gap / 18) end
			end
			last = atom
		end
		out[#out + 1] = atom.node
	end
	return out
end
--: is_function(spaced, { Parser, State, List(Atom), Optional(String) }, { List(Element) })

local function with_style(state, style)
	--: is(state, State); is(style, Number)
	return { style = math.min(3, style), variant = state.variant }
end
--: is_function(with_style, { State, Number }, { State })
local function with_variant(state, variant)
	--: is(state, State); is(variant, Optional(String))
	return { style = state.style, variant = variant }
end
--: is_function(with_variant, { State, Optional(String) }, { State })
-- Of what is above or below something.
local function in_script(state) --: is(state, State)
	return with_style(state, state.style < 2 and 2 or 3)
end
--: is_function(in_script, { State }, { State })

-- Letters ------------------------------------------------------------------------------

local function is_letter(cp)
	--: is(cp, Number)
	return cp >= 0x41 and cp <= 0x5A or cp >= 0x61 and cp <= 0x7A or cp >= 0xC0 and cp <= 0x24F and cp ~= 0xD7 and cp ~= 0xF7 or cp >= 0x370 and cp <= 0x52F or cp >= 0x2135 and cp <= 0x2138 or
		cp >= 0x1D400 and cp <= 0x1D7CB
end
--: is_function(is_letter, { Number }, { Boolean })

-- Letters or digits of one style. A single one alone in its <mi> would be slanted, if it doesn't say otherwise.
local function letter(name, text, variant)
	--: is(name, String); is(text, String); is(variant, Optional(String))
	local cps, out = utf8.decode(text), {}
	--: is(out, List(String))
	local first = 0
	for i, cp in ipairs(cps) do
		local to = variant and letters.styled(cp, variant) or cp
		-- Digits aren't slanted, but are bold.
		if to == cp and variant and variant:find("bold", 1, true) then to = letters.styled(cp, "bold") end
		out[i] = utf8.char(to)
		if i == 1 then first = to end
	end
	local is_changed = name == "mi" and #cps == 1 and letters.styled(first, "italic") ~= first
	return token(name, table.concat(out), variant and is_changed and { mathvariant = "normal" } or nil)
end
--: is_function(letter, { String, String, Optional(String) }, { Element })

-- Atoms ------------------------------------------------------------------------------

local function atoms_until(p, state, close)
	--: is(p, Parser); is(state, State); is(close, Optional(String))
	return p.read(p, state, close)
end
--: is_function(atoms_until, { Parser, State, Optional(String) }, { List(Atom) })

-- A group or a single atom, as what it is made of.
local function argument_atoms(p, state, what)
	--: is(p, Parser); is(state, State); is(what, String)
	local one, after = peek(p)
	if one == "{" then
		p.at = after
		local atoms = atoms_until(p, state, "}")
		if not next_is(p, "}") then fail(p, "a { without }") end
		return atoms
	end
	if not one or one == "}" or one == "&" or one == "\\\\" or one == "^" or one == "_" then
		fail(p, what .. " without what belongs to it")
		return {}
	end
	if one:find("^%d$") then
		p.at = after
		return { new_atom("ord", letter("mn", one, state.variant), nil, nil) }
	end
	return atoms_until(p, state, nil)
end
--: is_function(argument_atoms, { Parser, State, String }, { List(Atom) })

local function argument(p, state, what)
	--: is(p, Parser); is(state, State); is(what, String)
	return row_of(spaced(p, state, argument_atoms(p, state, what), nil))
end
--: is_function(argument, { Parser, State, String }, { Element })

-- An argument as an atom that keeps its class if it is a single one.
local function argument_atom(p, state, what)
	--: is(p, Parser); is(state, State); is(what, String)
	local atoms = argument_atoms(p, state, what)
	local only = atoms[1]
	if only and #atoms == 1 and only.class ~= "space" then return only end
	return new_atom("ord", row_of(spaced(p, state, atoms, nil)), nil, nil)
end
--: is_function(argument_atom, { Parser, State, String }, { Atom })

-- What is after an atom: ^, _, primes, \limits.
local function scripted(p, state, atom)
	--: is(p, Parser); is(state, State); is(atom, Atom)
	local sub, sup, primes = nil, nil, 0
	--: is(sub, Optional(Element)); is(sup, Optional(Element))
	while true do
		local one, after = peek(p)
		if one == "^" then
			p.at = after
			if sup then fail(p, "two superscripts of the same thing") end
			sup = argument(p, in_script(state), "^")
		elseif one == "_" then
			p.at = after
			if sub then fail(p, "two subscripts of the same thing") end
			sub = argument(p, in_script(state), "_")
		elseif one == "'" or one == "’" then
			if sup then fail(p, "two superscripts of the same thing") end
			p.at, primes = after, primes + 1
		elseif one == "\\limits" or one == "\\nolimits" then
			if atom.class ~= "op" then fail(p, "\\limits of what has none") end
			p.at = after
			atom.limits = one == "\\limits" and "always" or "never"
		else break end
	end
	if primes > 0 then
		local text = primes == 1 and "′" or primes == 2 and "″" or primes == 3 and "‴" or primes == 4 and "⁗" or ("′"):rep(primes)
		local prime = operator(p, "ord", text, nil)
		sup = sup and row_of({ prime.node, sup }) or prime.node
	end
	local wanted, limits = atom.core and p.wanted[atom.core], atom.limits
	if wanted then wanted.is_movable = limits == "movable" end
	if not sub and not sup then return atom end
	-- Without an operator to say it, nothing moves them.
	local is_around = limits == "always" or limits == "movable" and (wanted ~= nil or state.style == 0)
	local name = is_around and (sub and sup and "munderover" or sub and "munder" or "mover") or sub and sup and "msubsup" or sub and "msub" or "msup"
	local node = new(name)
	trees.add(node, atom.node)
	if sub then trees.add(node, sub) end
	if sup then trees.add(node, sup) end
	return new_atom(atom.class, node, atom.core, nil)
end
--: is_function(scripted, { Parser, State, Atom }, { Atom })

local function sign(p, state, class, text)
	--: is(p, Parser); is(state, State); is(class, String); is(text, String)
	if class == "letter" then return new_atom("ord", letter("mi", text, state.variant), nil, nil) end
	if class == "upright" then return new_atom("ord", letter("mi", text, state.variant or "normal"), nil, nil) end
	if class == "inner" then return new_atom("inner", token("mi", text), nil, nil) end
	if class == "function" then return new_atom("op", token("mi", text), nil, nil) end
	if class == "op" or class == "limit" or class == "integral" then
		local atom = operator(p, "op", text, nil)
		if class ~= "integral" then atom.limits = "movable" end
		return atom
	end
	return operator(p, class, text, class == "open" and "prefix" or class == "close" and "postfix" or nil)
end
--: is_function(sign, { Parser, State, String, String }, { Atom })

-- What single characters are; any other is looked up in the operator dictionary.
local PLAIN = { ["+"] = "bin", ["-"] = "bin", ["*"] = "bin", ["="] = "rel", ["<"] = "rel", [">"] = "rel", [":"] = "rel", ["("] = "open", ["["] = "open", [")"] = "close", ["]"] = "close", ["!"] = "close", ["?"] = "close",
	[","] = "punct", [";"] = "punct", ["/"] = "ord", ["|"] = "bar", ["."] = "upright", ["\""] = "upright", ["@"] = "upright", ["`"] = "upright" }
--: is(PLAIN, Map(String, String))

local function character(p, state, text)
	--: is(p, Parser); is(state, State); is(text, String)
	local class = PLAIN[text]
	if class then
		if class == "bar" then return operator(p, "ord", "|", "prefix") end
		return sign(p, state, class, text == "-" and "−" or text == "*" and "∗" or text)
	end
	local cp = utf8.decode(text)[1] or 0
	if is_letter(cp) then
		return sign(p, state, cp >= 0x391 and cp <= 0x3A9 and "upright" or "letter", text)
	end
	local infix, prefix, postfix = operators.known(text, "infix"), operators.known(text, "prefix"), operators.known(text, "postfix")
	if prefix and prefix.is_large then return sign(p, state, prefix.has_movable_limits and "op" or "integral", text) end
	if infix then return sign(p, state, infix.left == 5 and "rel" or infix.left > 0 and "bin" or infix.right > 0 and "punct" or "ord", text) end
	if prefix and prefix.is_stretchy then return sign(p, state, "open", text) end
	if postfix and postfix.is_stretchy then return sign(p, state, "close", text) end
	return new_atom("ord", letter("mi", text, state.variant or "normal"), nil, nil)
end
--: is_function(character, { Parser, State, String }, { Atom })

-- Text ------------------------------------------------------------------------------

local FORMS = { textbf = "font-weight: bold", textit = "font-style: italic", emph = "font-style: italic", textsl = "font-style: italic", textmd = "", textup = "", text = "", textrm = "", textnormal = "", mbox = "", hbox = "" }
--: is(FORMS, Map(String, String))
local TEXT_VARIANTS = { texttt = "monospace", textsf = "sans-serif" }
--: is(TEXT_VARIANTS, Map(String, String))
local IN_TEXT = { ["\\%"] = "%", ["\\$"] = "$", ["\\&"] = "&", ["\\#"] = "#", ["\\_"] = "_", ["\\{"] = "{", ["\\}"] = "}", ["\\ "] = " ", ["\\,"] = "\226\128\137", ["\\;"] = "\226\128\133", ["\\:"] = "\226\128\133", ["\\!"] = "",
	["\\quad"] = "\226\128\131", ["\\qquad"] = "\226\128\131\226\128\131", ["\\ldots"] = "…", ["\\dots"] = "…", ["\\textbackslash"] = "\\", ["\\textendash"] = "–", ["\\textemdash"] = "—", ["~"] = "\194\160",
	["\\S"] = "§", ["\\P"] = "¶", ["\\degree"] = "°", ["\\textdegree"] = "°", ["\\ss"] = "ß" }
--: is(IN_TEXT, Map(String, String))

-- Text up to its "}", which is read, as <mtext>, with the formulas in it.
local function text_until(p, state, style, variant, out)
	--: is(p, Parser); is(state, State); is(style, String); is(variant, Optional(String)); is(out, List(Element))
	local parts = {}
	--: is(parts, List(String))
	local function finish()
		-- What is at the ends of a token isn't drawn, unless it can't be a line's end.
		local text = table.concat(parts):gsub("%s+", " "):gsub("^ ", "\194\160"):gsub(" $", "\194\160"):gsub("``", "“"):gsub("''", "”"):gsub("%-%-%-", "—"):gsub("%-%-", "–"):gsub("'", "’"):gsub("`", "‘")
		parts = {}
		if text == "" then return end
		if variant then
			local shown = {}
			--: is(shown, List(String))
			for i, cp in ipairs(utf8.decode(text)) do shown[i] = utf8.char(letters.styled(cp, variant)) end
			text = table.concat(shown)
		end
		out[#out + 1] = token("mtext", text, style ~= "" and { style = style } or nil)
	end
	--: is_function(finish, {}, {})
	p.deep = p.deep + 1
	if p.deep > DEEPEST then fail(p, ("more than %d groups inside each other"):format(DEEPEST)) end
	while true do
		local source, at = p.source, p.at
		local name, after = source:match("^(\\%a+)%s*()", at)
		if not name then name, after = source:match("^(\\?[^\128-\191][\128-\191]*)()", at) end
		if not name or not after then
			fail(p, "a { without }")
			break
		end
		p.at = after
		local known, command = IN_TEXT[name], name:match("^\\(%a+)$") or ""
		if known then parts[#parts + 1] = known
		elseif name == "}" then break
		elseif name == "{" then
			finish()
			text_until(p, state, style, variant, out)
		elseif name == "$" or name == "\\(" then
			finish()
			local close = name == "$" and "$" or "\\)"
			local inner = with_style(state, math.max(1, state.style))
			out[#out + 1] = row_of(spaced(p, inner, atoms_until(p, inner, close), nil))
			if not next_is(p, close) then fail(p, "a $ in a text without a second one") end
		elseif FORMS[command] or TEXT_VARIANTS[command] then
			finish()
			if not next_is(p, "{") then fail(p, name) end
			local own = FORMS[command] or ""
			text_until(p, state, style ~= "" and own ~= "" and style ~= own and style .. "; " .. own or own ~= "" and own or style, TEXT_VARIANTS[command] or variant, out)
		elseif name:sub(1, 1) == "\\" then
			fail(p, name)
			break
		else parts[#parts + 1] = name end
	end
	finish()
	p.deep = p.deep - 1
end
--: is_function(text_until, { Parser, State, String, Optional(String), List(Element) }, {})

-- Tables ------------------------------------------------------------------------------

-- What a column looks like: style: of its cells; class: what is before the first atom.
--: Column = { style = String, class = Optional(String) }
-- column(index) -> how a column is.
--: Table = { state = State, attributes = Map(String, String), column = Function({ Number }, { Optional(Column) }) }

local LENGTHS = { em = 1, ex = 0.431, mu = 1 / 18, pt = 0.1, pc = 1.2, px = 0.075, mm = 0.2845, cm = 2.845, ["in"] = 7.227, sp = 0.1 / 65536, bp = 0.10037 }
--: is(LENGTHS, Map(String, Number))
-- In em of a font of 10 points.
local function length(text)
	--: is(text, String)
	local number, unit = text:match("^%s*([+-]?%s*%d*%.?%d*)%s*(%a%a)")
	local by, value = unit and LENGTHS[unit], number and tonumber((number:gsub("%s", "")))
	return by and value and value * by
end
--: is_function(length, { String }, { Optional(Number) })

-- Cells up to a token that isn't read.
local function table_until(p, how, close)
	--: is(p, Parser); is(how, Table); is(close, String)
	local element = new("mtable", how.attributes)
	local is_lined = false
	while true do
		while next_is(p, "\\hline") do is_lined = true end
		local line, is_any, index = new("mtr"), false, 0
		while true do
			index = index + 1
			local column = how.column(index)
			if not column then
				fail(p, "more columns than there may be")
				break
			end
			local atoms = atoms_until(p, how.state, close)
			local cell = new("mtd", (column.style ~= "" or is_lined) and { style = column.style .. (is_lined and (column.style ~= "" and "; " or "") .. "border-top: 0.05em solid" or "") } or nil)
			for _, one in ipairs(spaced(p, how.state, atoms, column.class)) do trees.add(cell, one) end
			is_any = is_any or #atoms > 0
			trees.add(line, cell)
			if not next_is(p, "&") then break end
			is_any = true
		end
		local is_more = next_is(p, "\\\\") or next_is(p, "\\cr") or next_is(p, "\\newline")
		if is_more then
			next_is(p, "*")
			raw_option(p)
		end
		-- After the last \\ there is no row.
		if is_any or is_more then trees.add(element, line)
		elseif is_lined then
			local last = element.nodes[#element.nodes]
			if last and last.is == "element" then
				for _, cell in ipairs(trees.all(last, "mtd")) do
					if cell.parent == last then
						local style = cell.attributes.style
						cell.attributes.style = (style and style .. "; " or "") .. "border-bottom: 0.05em solid"
					end
				end
			else return element
			end
		end
		if not is_more then return element end
		is_lined = false
	end
end
--: is_function(table_until, { Parser, Table, String }, { Element })

-- What is in a cell of MathML is a block, which only the second of these moves in Chromium.
local LEFT, RIGHT = "text-align: left", "text-align: right; text-align: -webkit-right"
local SIDES = { left = LEFT, right = RIGHT }
--: is(SIDES, Map(String, String))
local NARROW = "padding-left: 0; padding-right: 0"

-- Right, left, right, left, with a space after each pair.
local function in_pairs(index)
	--: is(index, Number)
	if index % 2 == 0 then return { style = "text-align: left; " .. NARROW, class = "ord" } end
	return { style = "text-align: right; text-align: -webkit-right; padding-left: " .. (index == 1 and "0" or "2em") .. "; padding-right: 0", class = nil }
end
--: is_function(in_pairs, { Number }, { Optional(Column) })
local function in_middle() return { style = "", class = nil } end
--: is_function(in_middle, { Number }, { Optional(Column) })
local function in_one(index)
	--: is(index, Number)
	if index > 1 then return nil end
	return { style = NARROW, class = nil }
end
--: is_function(in_one, { Number }, { Optional(Column) })
local function on_left(index)
	--: is(index, Number)
	return { style = "text-align: left" .. (index == 1 and "; padding-left: 0.1em" or ""), class = nil }
end
--: is_function(on_left, { Number }, { Optional(Column) })

-- The columns of \begin{array}{...}.
local function columns_of(p, text)
	--: is(p, Parser); is(text, String)
	local columns, line = {}, ""
	--: is(columns, List(Column))
	local at = 1
	while at <= #text do
		local one = text:sub(at, at)
		local side = one == "l" and "left" or one == "r" and "right" or one == "c" and "" or nil
		at = at + 1
		if side then
			columns[#columns + 1] = { style = (side ~= "" and SIDES[side] or "") .. (line ~= "" and (side ~= "" and "; " or "") .. line or ""), class = nil }
			line = ""
		elseif one == "|" then
			local last = columns[#columns]
			if text:find("[lcr]", at) then line = "border-left: 0.05em solid"
			elseif last then last.style = (last.style ~= "" and last.style .. "; " or "") .. "border-right: 0.05em solid" end
		elseif text:find("^@{}", at - 1) then at = at + 2
		elseif not one:find("%s") then
			fail(p, "\\begin{array}{" .. text .. "}")
			break
		end
	end
	return columns
end
--: is_function(columns_of, { Parser, String }, { List(Column) })

--: Kind = { column = Function({ Number }, { Optional(Column) }), open = String, close = String, style = Number }
local KINDS = {
	matrix = { column = in_middle, open = "", close = "", style = 1 }, pmatrix = { column = in_middle, open = "(", close = ")", style = 1 }, bmatrix = { column = in_middle, open = "[", close = "]", style = 1 },
	Bmatrix = { column = in_middle, open = "{", close = "}", style = 1 }, vmatrix = { column = in_middle, open = "|", close = "|", style = 1 }, Vmatrix = { column = in_middle, open = "‖", close = "‖", style = 1 },
	smallmatrix = { column = function() return { style = "padding: 0.2ex 0.2em", class = nil } end, open = "", close = "", style = 2 },
	cases = { column = on_left, open = "{", close = "", style = 1 }, dcases = { column = on_left, open = "{", close = "", style = 0 }, rcases = { column = on_left, open = "", close = "}", style = 1 },
	drcases = { column = on_left, open = "", close = "}", style = 0 }, gathered = { column = in_one, open = "", close = "", style = 0 }, aligned = { column = in_pairs, open = "", close = "", style = 0 },
	array = { column = in_middle, open = "", close = "", style = 1 }, subarray = { column = in_one, open = "", close = "", style = 1 },
}
--: is(KINDS, Map(String, Kind))
for name, same in pairs({ align = "aligned", ["align*"] = "aligned", alignat = "aligned", ["alignat*"] = "aligned", alignedat = "aligned", split = "aligned", flalign = "aligned", ["flalign*"] = "aligned", eqnarray = "aligned",
	["eqnarray*"] = "aligned", gather = "gathered", ["gather*"] = "gathered", equation = "gathered", ["equation*"] = "gathered", multline = "gathered", ["multline*"] = "gathered", displaymath = "gathered",
	darray = "array" }) do KINDS[name] = KINDS[same] end

local function environment(p, state)
	--: is(p, Parser); is(state, State)
	local name = raw(p, "\\begin")
	local kind = KINDS[name]
	if not kind then
		fail(p, "\\begin{" .. name .. "}")
		return new_atom("ord", new("mrow"), nil, nil)
	end
	local column = kind.column
	if name == "array" or name == "darray" or name == "subarray" then
		raw_option(p)
		local columns = columns_of(p, raw(p, "\\begin{" .. name .. "}"))
		if name ~= "subarray" then column = function(index) return columns[index] end end
	elseif name:find("alignat", 1, true) or name:find("alignedat", 1, true) then raw(p, "\\begin{" .. name .. "}")
	elseif name == "eqnarray" or name == "eqnarray*" then
		column = function(index)
			if index > 3 then return nil end
			return { style = (index == 1 and RIGHT .. "; " or index == 3 and LEFT .. "; " or "") .. NARROW, class = index > 1 and "ord" or nil }
		end
		--: is_function(column, { Number }, { Optional(Column) })
	elseif kind.style == 0 then raw_option(p) end
	local is_small = name == "smallmatrix"
	local style = name == "darray" and 0 or kind.style
	local element = table_until(p, { state = with_style(state, math.max(style, state.style >= 2 and state.style or 0)), attributes = style == 0 and { displaystyle = "true" } or {}, column = column }, "\\end")
	if not next_is(p, "\\end") or raw(p, "\\end") ~= name then fail(p, "\\begin{" .. name .. "} without its \\end") end
	if is_small then element = around("mstyle", { scriptlevel = "1" }, { element }) end
	if kind.open == "" and kind.close == "" then return new_atom("ord", element, nil, nil) end
	local parts = {}
	--: is(parts, List(Element))
	if kind.open ~= "" then parts[#parts + 1] = stretching(p, "open", kind.open, "prefix").node end
	parts[#parts + 1] = element
	if kind.close ~= "" then parts[#parts + 1] = stretching(p, "close", kind.close, "postfix").node end
	return new_atom((name:find("cases", 1, true)) and "ord" or "inner", around("mrow", nil, parts), nil, nil)
end
--: is(environment, Command)

-- Commands ------------------------------------------------------------------------------

local FENCES = { ["<"] = "⟨", [">"] = "⟩", ["/"] = "/", ["|"] = "|", ["("] = "(", [")"] = ")", ["["] = "[", ["]"] = "]", ["."] = "" }
--: is(FENCES, Map(String, String))
for name in ("{ } | lbrace rbrace lbrack rbrack langle rangle lfloor rfloor lceil rceil lgroup rgroup lmoustache rmoustache lvert rvert lVert rVert vert Vert ulcorner urcorner llcorner lrcorner llbracket rrbracket backslash " ..
	"uparrow downarrow updownarrow Uparrow Downarrow Updownarrow"):gmatch("%S+") do
	local symbol = symbols[name]
	if symbol then FENCES["\\" .. name] = symbol.text end
end

local function fence(p, what)
	--: is(p, Parser); is(what, String)
	local one, after = peek(p)
	local text = one and (FENCES[one] or (operators.known(one, "prefix") or operators.known(one, "postfix")) and one)
	if not text then
		fail(p, what .. (one and " " .. one or " without what belongs to it"))
		return ""
	end
	p.at = after
	return text
end
--: is_function(fence, { Parser, String }, { String })

local COMMANDS = {}
--: is(COMMANDS, Map(String, Command))

-- The styles of formulas, as <mstyle> says them.
local function styled(style, nodes)
	--: is(style, Number); is(nodes, List(Element))
	return around("mstyle", { displaystyle = style == 0 and "true" or "false", scriptlevel = tostring(math.max(0, style - 1)) }, nodes)
end
--: is_function(styled, { Number, List(Element) }, { Element })

-- line: how thick it is, nil: as usual. style: nil: that of the formula.
local function fraction(p, state, what, line, style)
	--: is(p, Parser); is(state, State); is(what, String); is(line, Optional(String)); is(style, Optional(Number))
	local own = with_style(state, style or state.style)
	local inner = with_style(own, own.style + 1)
	local above = argument(p, inner, what)
	local node = around("mfrac", line and { linethickness = line } or nil, { above, argument(p, inner, what) })
	if style and style ~= state.style then node = styled(style, { node }) end
	return node
end
--: is_function(fraction, { Parser, State, String, Optional(String), Optional(Number) }, { Element })
for name, style in pairs({ frac = -1, dfrac = 0, cfrac = 0, tfrac = 1 }) do
	COMMANDS[name] = function(p, state)
		if name == "cfrac" then raw_option(p) end
		return new_atom("ord", fraction(p, state, "\\" .. name, nil, style >= 0 and style or nil), nil, nil)
	end
end

local function between(p, open, node, close)
	--: is(p, Parser); is(open, String); is(node, Element); is(close, String)
	return around("mrow", nil, { stretching(p, "open", open, "prefix").node, node, stretching(p, "close", close, "postfix").node })
end
--: is_function(between, { Parser, String, Element, String }, { Element })
for name, style in pairs({ binom = -1, dbinom = 0, tbinom = 1 }) do
	COMMANDS[name] = function(p, state) return new_atom("ord", between(p, "(", fraction(p, state, "\\" .. name, "0", style >= 0 and style or nil), ")"), nil, nil) end
end

function COMMANDS.sqrt(p, state)
	local index = nil
	--: is(index, Optional(Element))
	if next_is(p, "[") then
		local inner = with_style(state, 3)
		index = row_of(spaced(p, inner, atoms_until(p, inner, "]"), nil))
		if not next_is(p, "]") then fail(p, "\\sqrt[ without ]") end
	end
	if index then return new_atom("ord", around("mroot", nil, { argument(p, state, "\\sqrt"), index }), nil, nil) end
	return new_atom("ord", around("msqrt", nil, spaced(p, state, argument_atoms(p, state, "\\sqrt"), nil)), nil, nil)
end

function COMMANDS.left(p, state)
	local atoms, open = {}, fence(p, "\\left")
	--: is(atoms, List(Atom))
	-- Nothing is there where TeX has ".", but it counts for the spaces.
	atoms[1] = open ~= "" and stretching(p, "open", open, "prefix") or new_atom("open", new("mrow"), nil, nil)
	while true do
		for _, one in ipairs(atoms_until(p, state, "\\right")) do atoms[#atoms + 1] = one end
		if next_is(p, "\\middle") then
			atoms[#atoms + 1] = stretching(p, "middle", fence(p, "\\middle"), "prefix")
		else
			if not next_is(p, "\\right") then
				fail(p, "\\left without \\right")
				break
			end
			local close = fence(p, "\\right")
			atoms[#atoms + 1] = close ~= "" and stretching(p, "close", close, "postfix") or new_atom("close", new("mrow"), nil, nil)
			break
		end
	end
	local nodes = {}
	--: is(nodes, List(Element))
	for _, one in ipairs(spaced(p, state, atoms, nil)) do
		if one.name ~= "mrow" or #one.nodes > 0 then nodes[#nodes + 1] = one end
	end
	return new_atom("inner", around("mrow", nil, nodes), nil, nil)
end

for name, size in pairs({ big = 1.2, Big = 1.8, bigg = 2.4, Bigg = 3 }) do
	for ending, class in pairs({ [""] = "ord", l = "open", r = "close", m = "rel" }) do
		COMMANDS[name .. ending] = function(p)
			local text = fence(p, "\\" .. name .. ending)
			if text == "" then return new_atom(class, new("mrow"), nil, nil) end
			local atom = stretching(p, class, text, class == "close" and "postfix" or "prefix")
			atom.node.attributes.minsize, atom.node.attributes.maxsize = em(size), em(size)
			return atom
		end
	end
end

for name, width in pairs({ [","] = 3, thinspace = 3, [":"] = 4, [">"] = 4, medspace = 4, [";"] = 5, thickspace = 5, ["!"] = -3, negthinspace = -3, negmedspace = -4, negthickspace = -5, enspace = 9, enskip = 9, quad = 18, qquad = 36,
	[" "] = 6, space = 6, ["\n"] = 6, nobreakspace = 6 }) do
	COMMANDS[name] = function()
		if width >= 0 then return new_atom("space", space(width / 18), nil, nil) end
		-- <mspace> can't be narrower than nothing.
		return new_atom("space", new("mspace", { style = "margin-left: " .. em(width / 18) }), nil, nil)
	end
end
for _, name in ipairs({ "hspace", "mspace", "kern", "mkern", "hskip", "mskip" }) do
	COMMANDS[name] = function(p)
		local text = nil
		--: is(text, Optional(String))
		if name:find("space", 1, true) then
			next_is(p, "*")
			text = raw(p, "\\" .. name)
		else
			skip(p)
			local found, after = p.source:match("^([+-]?%d*%.?%d*%s*%a%a)()", p.at)
			if found and after then text, p.at = found, after end
		end
		local width = text and length(text)
		if not width then
			fail(p, "\\" .. name .. "{" .. (text or "") .. "}")
			return new_atom("space", new("mrow"), nil, nil)
		end
		if width >= 0 then return new_atom("space", space(width), nil, nil) end
		return new_atom("space", new("mspace", { style = "margin-left: " .. em(width) }), nil, nil)
	end
end

-- What isn't seen or says nothing of a formula alone.
for _, name in ipairs({ "nonumber", "notag", "relax", "nobreak", "allowbreak", "displaylimits", "hfill", "strut", "mathstrut" }) do
	COMMANDS[name] = function() return new_atom("space", new("mrow"), nil, nil) end
end
function COMMANDS.label(p)
	raw(p, "\\label")
	return new_atom("space", new("mrow"), nil, nil)
end
function COMMANDS.tag(p, state)
	local is_bare, nodes = next_is(p, "*"), { space(2) }
	if not is_bare then nodes[#nodes + 1] = token("mtext", "(") end
	if next_is(p, "{") then text_until(p, state, "", nil, nodes) else fail(p, "\\tag") end
	if not is_bare then nodes[#nodes + 1] = token("mtext", ")") end
	return new_atom("space", around("mrow", nil, nodes), nil, nil)
end

for name, style in pairs(FORMS) do
	COMMANDS[name] = function(p, state)
		local nodes = {}
		--: is(nodes, List(Element))
		if next_is(p, "{") then text_until(p, state, style, nil, nodes) else nodes[1] = token("mtext", raw(p, "\\" .. name), style ~= "" and { style = style } or nil) end
		return new_atom("ord", row_of(nodes), nil, nil)
	end
end
for name, variant in pairs(TEXT_VARIANTS) do
	COMMANDS[name] = function(p, state)
		local nodes = {}
		--: is(nodes, List(Element))
		if next_is(p, "{") then text_until(p, state, "", variant, nodes) else fail(p, "\\" .. name) end
		return new_atom("ord", row_of(nodes), nil, nil)
	end
end

for name, variant in pairs({ mathrm = "normal", mathup = "normal", mathbf = "bold", mathit = "italic", boldsymbol = "bold-italic", bm = "bold-italic", pmb = "bold-italic", mathbfit = "bold-italic", mathbb = "double-struck",
	Bbb = "double-struck", mathcal = "script", mathscr = "script", mathfrak = "fraktur", frak = "fraktur", mathsf = "sans-serif", mathtt = "monospace", mathnormal = "" }) do
	COMMANDS[name] = function(p, state)
		local atom = argument_atom(p, with_variant(state, variant ~= "" and variant or nil), "\\" .. name)
		if name == "boldsymbol" or name == "bm" or name == "pmb" then return atom end
		return new_atom("ord", atom.node, nil, nil)
	end
end

function COMMANDS.operatorname(p)
	local has_limits = next_is(p, "*")
	local text = raw(p, "\\operatorname")
	text = text:gsub("\\[,:; ]", "\226\128\137"):gsub("\\!", ""):gsub("%s+", ""):gsub("\\mathrm{([^{}]*)}", "%1"):gsub("\\text{([^{}]*)}", "%1"):gsub("[{}]", "")
	local odd = text:match("\\%a+") or text:match("\\.")
	if odd then fail(p, odd) end
	if not has_limits then return new_atom("op", token("mi", text, #utf8.decode(text) == 1 and { mathvariant = "normal" } or nil), nil, nil) end
	local atom = operator(p, "op", text, nil)
	atom.limits = "movable"
	return atom
end

for name, class in pairs({ mathop = "op", mathbin = "bin", mathrel = "rel", mathord = "ord", mathopen = "open", mathclose = "close", mathpunct = "punct", mathinner = "inner" }) do
	COMMANDS[name] = function(p, state)
		local atom = argument_atom(p, state, "\\" .. name)
		return new_atom(class, atom.node, atom.core, class == "op" and "movable" or nil)
	end
end

-- stretches: as wide as what it is on; is_below: under it. The sign is one that MathML's dictionary has.
local function accent(name, text, is_stretched, is_below)
	--: is(name, String); is(text, String); is(is_stretched, Boolean); is(is_below, Boolean)
	COMMANDS[name] = function(p, state)
		local base = argument(p, state, "\\" .. name)
		local mark = is_stretched and stretching(p, "ord", text, nil) or operator(p, "ord", text, nil)
		-- A brace has what it says above or below itself.
		local is_brace = name:find("brac", 1, true) ~= nil
		return new_atom(is_brace and "op" or "ord", around(is_below and "munder" or "mover", { [is_below and "accentunder" or "accent"] = "true" }, { base, mark.node }), nil, is_brace and "always" or nil)
	end
end
for name, text in ("hat ^ check ˇ tilde ~ acute ´ grave ` breve ˘ bar ¯ vec → dot ˙ ddot ¨ dddot ⃛ mathring ˚"):gmatch("(%S+) (%S+)") do accent(name, text, false, false) end
for name, text in ("widehat ̂ widecheck ˇ widetilde ~ overline ‾ overbrace ⏞ overbracket ⎴ overparen ⏜ overrightarrow → overleftarrow ← overleftrightarrow ↔"):gmatch("(%S+) (%S+)") do accent(name, text, true, false) end
for name, text in ("underline _ underbar _ underbrace ⏟ underbracket ⎵ underparen ⏝ underrightarrow → underleftarrow ← underleftrightarrow ↔ utilde ~"):gmatch("(%S+) (%S+)") do accent(name, text, true, true) end

for name, text in ("xrightarrow → xleftarrow ← xleftrightarrow ↔ xRightarrow ⇒ xLeftarrow ⇐ xLeftrightarrow ⇔ xmapsto ↦ xhookrightarrow ↪ xhookleftarrow ↩ xrightharpoonup ⇀ xleftharpoonup ↼ xrightleftharpoons ⇌ " ..
	"xtwoheadrightarrow ↠ xlongequal ="):gmatch("(%S+) (%S+)") do
	COMMANDS[name] = function(p, state)
		local inner, below = in_script(state), nil
		--: is(below, Optional(Element))
		if next_is(p, "[") then
			below = row_of(spaced(p, inner, atoms_until(p, inner, "]"), nil))
			if not next_is(p, "]") then fail(p, "\\" .. name .. "[ without ]") end
		end
		local atom = stretching(p, "rel", text, nil)
		local function wide(node)
			--: is(node, Element)
			return around("mrow", nil, { space(0.4), node, space(0.4) })
		end
		--: is_function(wide, { Element }, { Element })
		local above = wide(argument(p, inner, "\\" .. name))
		local node = below and around("munderover", nil, { atom.node, wide(below), above }) or around("mover", nil, { atom.node, above })
		return new_atom("rel", node, atom.core, nil)
	end
end

-- Something above or below an atom, which keeps its class.
for name, element in pairs({ overset = "mover", stackrel = "mover", underset = "munder" }) do
	COMMANDS[name] = function(p, state)
		local what = "\\" .. name
		local other = argument(p, in_script(state), what)
		local atom = argument_atom(p, state, what)
		return new_atom(name == "stackrel" and "rel" or atom.class, around(element, nil, { atom.node, other }), atom.core, nil)
	end
end

function COMMANDS.substack(p, state)
	if not next_is(p, "{") then fail(p, "\\substack") end
	local element = table_until(p, { state = state, attributes = {}, column = function() return { style = "padding: 0", class = nil } end }, "}")
	if not next_is(p, "}") then fail(p, "a { without }") end
	return new_atom("ord", element, nil, nil)
end

function COMMANDS.phantom(p, state) return new_atom("ord", around("mphantom", nil, { argument(p, state, "\\phantom") }), nil, nil) end
function COMMANDS.hphantom(p, state) return new_atom("ord", around("mpadded", { height = "0", depth = "0" }, { around("mphantom", nil, { argument(p, state, "\\hphantom") }) }), nil, nil) end
function COMMANDS.vphantom(p, state) return new_atom("ord", around("mpadded", { width = "0" }, { around("mphantom", nil, { argument(p, state, "\\vphantom") }) }), nil, nil) end
function COMMANDS.smash(p, state)
	raw_option(p)
	return new_atom("ord", around("mpadded", { height = "0", depth = "0" }, { argument(p, state, "\\smash") }), nil, nil)
end
for _, name in ipairs({ "mathrlap", "rlap" }) do
	COMMANDS[name] = function(p, state) return new_atom("ord", around("mpadded", { width = "0" }, { argument(p, state, "\\" .. name) }), nil, nil) end
end
-- A table with one cell, as MathML Core has no box otherwise.
function COMMANDS.boxed(p, state)
	local cell = around("mtd", { style = "border: 0.05em solid; padding: 0.3em 0.3em" }, { argument(p, with_style(state, 0), "\\boxed") })
	return new_atom("ord", around("mtable", { displaystyle = "true" }, { around("mtr", nil, { cell }) }), nil, nil)
end

local NOT = { ["="] = "≠", ["∈"] = "∉", ["∋"] = "∌", ["≡"] = "≢", ["∼"] = "≁", ["≃"] = "≄", ["≅"] = "≇", ["≈"] = "≉", ["<"] = "≮", [">"] = "≯", ["≤"] = "≰", ["≥"] = "≱", ["⊂"] = "⊄", ["⊃"] = "⊅", ["⊆"] = "⊈", ["⊇"] = "⊉",
	["∣"] = "∤", ["|"] = "∤", ["∥"] = "∦", ["∃"] = "∄", ["→"] = "↛", ["←"] = "↚", ["⇒"] = "⇏", ["⇐"] = "⇍", ["⇔"] = "⇎", ["↔"] = "↮", ["⊢"] = "⊬", ["⊨"] = "⊭", ["≺"] = "⊀", ["≻"] = "⊁" }
--: is(NOT, Map(String, String))
COMMANDS["not"] = function(p, state)
	local atom = argument_atom(p, state, "\\not")
	local first = atom.node.nodes[1]
	if first and first.is == "text" then first.text = NOT[first.text] or first.text .. "\204\184" else fail(p, "\\not") end
	return atom
end

for _, name in ipairs({ "pmod", "mod", "pod" }) do
	COMMANDS[name] = function(p, state)
		local nodes = { space(state.style == 0 and 1 or 4 / 9) }
		if name ~= "mod" then nodes[#nodes + 1] = operator(p, "open", "(", "prefix").node end
		if name ~= "pod" then
			nodes[#nodes + 1] = token("mi", "mod")
			nodes[#nodes + 1] = space(1 / 3)
		end
		nodes[#nodes + 1] = argument(p, state, "\\" .. name)
		if name ~= "mod" then nodes[#nodes + 1] = operator(p, "close", ")", "postfix").node end
		return new_atom("ord", around("mrow", nil, nodes), nil, nil)
	end
end

-- amsmath: between operators the points are as high as those.
function COMMANDS.dots(p)
	local one = peek(p)
	local symbol = one and symbols[one:match("^\\(.+)$") or ""]
	local class = symbol and symbol.class or one and PLAIN[one]
	return new_atom("inner", token("mi", (class == "bin" or class == "rel") and "⋯" or "…"), nil, nil)
end

COMMANDS.begin = environment

-- Rows ------------------------------------------------------------------------------

local STYLES = { ["\\displaystyle"] = 0, ["\\textstyle"] = 1, ["\\scriptstyle"] = 2, ["\\scriptscriptstyle"] = 3 }
--: is(STYLES, Map(String, Number))
-- Commands of old that hold to the end of the group.
local SWITCHES = { ["\\rm"] = "normal", ["\\bf"] = "bold", ["\\it"] = "italic", ["\\sf"] = "sans-serif", ["\\tt"] = "monospace", ["\\cal"] = "script" }
--: is(SWITCHES, Map(String, String))
local ENDS = { ["}"] = true, ["&"] = true, ["\\\\"] = true, ["\\cr"] = true, ["\\newline"] = true, ["\\end"] = true, ["\\right"] = true, ["\\middle"] = true, ["\\hline"] = true }
--: is(ENDS, Set(String))
local INFIX = { ["\\over"] = true, ["\\atop"] = true, ["\\choose"] = true }
--: is(INFIX, Set(String))

-- One atom without what is after it. one: its first token, which is read.
local function nucleus(p, state, one)
	--: is(p, Parser); is(state, State); is(one, String)
	local name = one:match("^\\(.+)$")
	if name then
		local command, symbol = COMMANDS[name], symbols[name]
		if command then return command(p, state) end
		if symbol then return sign(p, state, symbol.class, symbol.text) end
		fail(p, one)
		return new_atom("ord", new("mrow"), nil, nil)
	end
	if one == "{" then
		local atoms = atoms_until(p, state, "}")
		if not next_is(p, "}") then fail(p, "a { without }") end
		return new_atom("ord", row_of(spaced(p, state, atoms, nil)), nil, nil)
	end
	if one == "~" then return new_atom("space", space(1 / 3), nil, nil) end
	if one == "$" or one == "#" then fail(p, one) end
	if one:find("^%d$") then
		-- A number is one token; of its last digit are its scripts, which is the same.
		local more, after = p.source:match("^([%d.]*%d)()", p.at)
		if more and after then one, p.at = one .. more, after end
		return new_atom("ord", letter("mn", one, state.variant), nil, nil)
	end
	if state.variant and state.variant ~= "bold-italic" and one:find("^%a$") then
		-- Words in one token, but the last letter alone if it has scripts.
		local more, after = p.source:match("^(%a+)()", p.at)
		if more and after then
			if p.source:find("^%s*[%^_']", after) then more, after = more:sub(1, -2), after - 1 end
			one, p.at = one .. more, after
		end
		return new_atom("ord", letter("mi", one, state.variant), nil, nil)
	end
	return character(p, state, one)
end
--: is_function(nucleus, { Parser, State, String }, { Atom })

local function read_atoms(p, state, close)
	--: is(p, Parser); is(state, State); is(close, Optional(String))
	local atoms = {}
	--: is(atoms, List(Atom))
	p.deep = p.deep + 1
	if p.deep > DEEPEST then fail(p, ("more than %d groups inside each other"):format(DEEPEST)) end
	while true do
		local one, after = peek(p)
		if not one or one == close or ENDS[one] then break end
		p.at = after
		local style, variant = STYLES[one], SWITCHES[one]
		if style then
			local inner = with_style(state, style)
			atoms[#atoms + 1] = new_atom("ord", styled(style, spaced(p, inner, atoms_until(p, inner, close or "}"), nil)), nil, nil)
		elseif variant then
			for _, more in ipairs(atoms_until(p, with_variant(state, variant), close or "}")) do atoms[#atoms + 1] = more end
		elseif INFIX[one] then
			local inner = with_style(state, state.style + 1)
			local above = row_of(spaced(p, inner, atoms, nil))
			local node = around("mfrac", one ~= "\\over" and { linethickness = "0" } or nil, { above, row_of(spaced(p, inner, atoms_until(p, inner, close or "}"), nil)) })
			atoms = { new_atom("ord", one == "\\choose" and between(p, "(", node, ")") or node, nil, nil) }
		elseif one == "^" or one == "_" or one == "'" then
			-- Scripts of nothing.
			p.at = after - #one
			atoms[#atoms + 1] = scripted(p, state, new_atom("ord", new("mrow"), nil, nil))
		else
			local atom = nucleus(p, state, one)
			atoms[#atoms + 1] = close and atom.class ~= "space" and scripted(p, state, atom) or atom
		end
		if not close then break end
	end
	p.deep = p.deep - 1
	return atoms
end
--: is_function(read_atoms, { Parser, State, Optional(String) }, { List(Atom) })

-- What each operator is to be, where MathML's dictionary has it otherwise.
local function said(p, root)
	--: is(p, Parser); is(root, Element)
	for _, one in ipairs(trees.all(root, "mo")) do
		local wanted, text, parent = p.wanted[one], trees.words(one), one.parent
		if wanted and parent then
			local count = #parent.nodes
			local form = count > 1 and (one.index == 1 and "prefix" or one.index == count and "postfix") or "infix"
			local own = operators.properties(text, form, false)
			local attributes, asked = one.attributes, wanted.form
			if asked then
				local meant = operators.properties(text, asked, true)
				if meant ~= own then
					attributes.form = asked
					own = meant
				end
			end
			if wanted.left ~= own.left then attributes.lspace = wanted.left == 0 and "0" or em(wanted.left / 18) end
			if wanted.right ~= own.right then attributes.rspace = wanted.right == 0 and "0" or em(wanted.right / 18) end
			if wanted.is_stretchy ~= own.is_stretchy then attributes.stretchy = tostring(wanted.is_stretchy) end
			if wanted.is_stretchy and not own.is_symmetric and not operators.is_across(utf8.decode(text)[1] or 0) then attributes.symmetric = "true" end
			local has_limits = parent.name == "munder" or parent.name == "mover" or parent.name == "munderover"
			if wanted.is_movable ~= own.has_movable_limits and (has_limits or wanted.is_movable) then attributes.movablelimits = tostring(wanted.is_movable) end
		end
	end
end
--: is_function(said, { Parser, Element }, {})

function M.read(source, is_display)
	--: is(source, String); is(is_display, Boolean)
	local p = { source = source, at = 1, deep = 0, wanted = {}, problem = nil, read = read_atoms }
	--: is(p, Parser)
	local state = { style = is_display and 0 or 1, variant = nil }
	--: is(state, State)
	local atoms = atoms_until(p, state, "")
	local rest = peek(p)
	-- Rows without an environment, as KaTeX has them.
	if rest == "\\\\" or rest == "\\newline" then
		p.at = 1
		local element = table_until(p, { state = state, attributes = is_display and { displaystyle = "true" } or {}, column = in_one }, "")
		atoms, rest = { new_atom("ord", element, nil, nil) }, peek(p)
	end
	if rest then fail(p, rest == "}" and "a } without {" or rest) end
	local problem = p.problem
	if problem then return nil, problem end
	-- What a reader copies, and what a screen reader can say, is the source.
	local semantics = around("semantics", nil, { around("mrow", nil, spaced(p, state, atoms, nil)), token("annotation", source, { encoding = "application/x-tex" }) })
	local root = around("math", is_display and { display = "block" } or nil, { semantics })
	said(p, root)
	return root
end
--: is_function(M.read, { String, Boolean }, { Optional(Element), Optional(String) })

return M
