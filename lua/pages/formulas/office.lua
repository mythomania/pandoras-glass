-- Formulas of Word and PowerPoint, OMML (ECMA-376, part 1, 22.1), as a MathML tree.
--
--   office.read(source) -> the <math> Element, or nil and what in it isn't known, as "<m:foo>". source: an <m:oMath> or <m:oMathPara>
local letters = require("pages.formulas.letters")
local operators = require("pages.formulas.operators")
local tags = require("documents.tags")
local trees = require("pages.tree")
local utf8 = require("unicode.utf8")

--: local Element = trees.Element
--: local Tag = tags.Element

local M = {}

--: Reader = { source = String, problem = Optional(String), content = Function({ Reader, Tag }, { List(Element) }) }
--: Maker = Function({ Reader, Tag }, { Element })

local function around(name, attributes, nodes)
	--: is(name, String); is(attributes, Map(String, String)); is(nodes, List(Element))
	local element = trees.element(name, attributes, -1, "math")
	for _, one in ipairs(nodes) do trees.add(element, one) end
	return element
end
--: is_function(around, { String, Map(String, String), List(Element) }, { Element })
local function token(name, text, attributes)
	--: is(name, String); is(text, String); is(attributes, Map(String, String))
	local element = trees.element(name, attributes, -1, "math")
	trees.add(element, trees.text(text))
	return element
end
--: is_function(token, { String, String, Map(String, String) }, { Element })

-- What is in a child, as one element.
local function part(reader, tag, name)
	--: is(reader, Reader); is(tag, Tag); is(name, String)
	local child = tags.child(tag, name)
	local nodes = child and reader.content(reader, child) or {}
	local first = nodes[1]
	return first and #nodes == 1 and first or around("mrow", {}, nodes)
end
--: is_function(part, { Reader, Tag, String }, { Element })

-- A property, such as <m:chr m:val="→"/> in <m:accPr>; nil if it isn't there, "" if it has no value.
local function property(tag, group, name)
	--: is(tag, Tag); is(group, String); is(name, String)
	local properties = tags.child(tag, group)
	local one = properties and tags.child(properties, name)
	if not one then return nil end
	return tags.attribute(one, "val") or ""
end
--: is_function(property, { Tag, String, String }, { Optional(String) })
local function is_on(tag, group, name)
	--: is(tag, Tag); is(group, String); is(name, String)
	local value = property(tag, group, name)
	return value ~= nil and value ~= "0" and value ~= "off" and value ~= "false"
end
--: is_function(is_on, { Tag, String, String }, { Boolean })

local SCRIPTS = { ["double-struck"] = "double-struck", fraktur = "fraktur", script = "script", ["sans-serif"] = "sans-serif", monospace = "monospace" }
--: is(SCRIPTS, Map(String, String))

local function run(reader, tag, out)
	--: is(reader, Reader); is(tag, Tag); is(out, List(Element))
	local parts = {}
	--: is(parts, List(String))
	for _, one in ipairs(tags.children(tag, "t")) do parts[#parts + 1] = tags.plain(reader.source, one, false) end
	local text = table.concat(parts)
	if is_on(tag, "rPr", "nor") then
		if text ~= "" then out[#out + 1] = token("mtext", (text:gsub("^ ", "\194\160"):gsub(" $", "\194\160")), {}) end
		return
	end
	local how, script = property(tag, "rPr", "sty") or "i", SCRIPTS[property(tag, "rPr", "scr") or ""]
	local variant = script or how == "p" and "normal" or how == "b" and "bold" or how == "bi" and "bold-italic" or nil
	local word, name = {}, ""
	--: is(word, List(String))
	local function finish()
		if #word == 0 then return end
		local all = table.concat(word)
		out[#out + 1] = token(name, all, name == "mi" and variant == "normal" and #utf8.decode(all) == 1 and { mathvariant = "normal" } or {})
		word = {}
	end
	for _, cp in ipairs(utf8.decode(text)) do
		local one = utf8.char(cp)
		if one == "-" then one = "−" end
		local is_operator = operators.known(one, "infix") or operators.known(one, "prefix") or operators.known(one, "postfix")
		if one:find("^[%d.]$") and (one ~= "." or name == "mn" and #word > 0) then
			if name ~= "mn" then finish() end
			word[#word + 1], name = utf8.char(letters.styled(cp, variant or "")), "mn"
		elseif one:find("^%s$") or one == "\194\160" then finish()
		elseif is_operator then
			finish()
			-- An operator with one side, though it isn't the first.
			local last, attributes = out[#out], {}
			--: is(attributes, Map(String, String))
			if operators.known(one, "prefix") and operators.known(one, "infix") and last and last.name == "mo" and not operators.known(trees.words(last), "postfix") then attributes.form = "prefix" end
			out[#out + 1] = token("mo", one, attributes)
		else
			-- Upright letters beside each other are a word, such as "sin".
			if name ~= "mi" or variant ~= "normal" then finish() end
			word[#word + 1], name = utf8.char(letters.styled(cp, variant or "")), "mi"
		end
	end
	finish()
end
--: is_function(run, { Reader, Tag, List(Element) }, {})

local MAKERS = {}
--: is(MAKERS, Map(String, Maker))

function MAKERS.f(reader, tag)
	local kind, above, below = property(tag, "fPr", "type"), part(reader, tag, "num"), part(reader, tag, "den")
	if kind == "lin" or kind == "skw" then return around("mrow", {}, { above, token("mo", "/", { lspace = "0", rspace = "0" }), below }) end
	return around("mfrac", kind == "noBar" and { linethickness = "0" } or {}, { above, below })
end
function MAKERS.rad(reader, tag)
	local index = part(reader, tag, "deg")
	if is_on(tag, "radPr", "degHide") or index.name == "mrow" and #index.nodes == 0 then return around("msqrt", {}, { part(reader, tag, "e") }) end
	return around("mroot", {}, { part(reader, tag, "e"), index })
end
function MAKERS.sSup(reader, tag) return around("msup", {}, { part(reader, tag, "e"), part(reader, tag, "sup") }) end
function MAKERS.sSub(reader, tag) return around("msub", {}, { part(reader, tag, "e"), part(reader, tag, "sub") }) end
function MAKERS.sSubSup(reader, tag) return around("msubsup", {}, { part(reader, tag, "e"), part(reader, tag, "sub"), part(reader, tag, "sup") }) end
function MAKERS.sPre(reader, tag)
	return around("mmultiscripts", {}, { part(reader, tag, "e"), around("mprescripts", {}, {}), part(reader, tag, "sub"), part(reader, tag, "sup") })
end
function MAKERS.nary(reader, tag)
	local sign, at = property(tag, "naryPr", "chr") or "∫", property(tag, "naryPr", "limLoc")
	-- Without it as the document's naryLim and intLim say, and these are above and below, and beside an integral, unless it says something else.
	local is_around = at == "undOvr" or at == nil and not sign:find("^\226\136[\171-\179]$")
	local nodes = { token("mo", sign ~= "" and sign or "∫", is_around and { movablelimits = "false" } or {}) }
	local has_sub, has_sup = not is_on(tag, "naryPr", "subHide"), not is_on(tag, "naryPr", "supHide")
	if has_sub then nodes[#nodes + 1] = part(reader, tag, "sub") end
	if has_sup then nodes[#nodes + 1] = part(reader, tag, "sup") end
	local name = has_sub and has_sup and (is_around and "munderover" or "msubsup") or has_sub and (is_around and "munder" or "msub") or has_sup and (is_around and "mover" or "msup") or "mrow"
	return around("mrow", {}, { around(name, {}, nodes), part(reader, tag, "e") })
end
function MAKERS.d(reader, tag)
	local open, close, between = property(tag, "dPr", "begChr") or "(", property(tag, "dPr", "endChr") or ")", property(tag, "dPr", "sepChr") or "|"
	local nodes = {}
	--: is(nodes, List(Element))
	if open ~= "" then nodes[1] = token("mo", open, { form = "prefix", stretchy = "true" }) end
	for i, one in ipairs(tags.children(tag, "e")) do
		if i > 1 and between ~= "" then nodes[#nodes + 1] = token("mo", between, { form = "prefix", stretchy = "true" }) end
		nodes[#nodes + 1] = around("mrow", {}, reader.content(reader, one))
	end
	if close ~= "" then nodes[#nodes + 1] = token("mo", close, { form = "postfix", stretchy = "true" }) end
	return around("mrow", {}, nodes)
end
MAKERS["func"] = function(reader, tag) return around("mrow", {}, { part(reader, tag, "fName"), trees.element("mspace", { width = "0.1667em" }, -1, "math"), part(reader, tag, "e") }) end
function MAKERS.limLow(reader, tag) return around("munder", {}, { part(reader, tag, "e"), part(reader, tag, "lim") }) end
function MAKERS.limUpp(reader, tag) return around("mover", {}, { part(reader, tag, "e"), part(reader, tag, "lim") }) end

-- Marks that Word has as combining ones, as those that stand alone.
local MARKS = { ["\204\128"] = "`", ["\204\129"] = "´", ["\204\130"] = "^", ["\204\131"] = "~", ["\204\132"] = "¯", ["\204\133"] = "‾", ["\204\134"] = "˘", ["\204\135"] = "˙", ["\204\136"] = "¨", ["\204\138"] = "˚", ["\204\140"] = "ˇ",
	["\226\131\151"] = "→", ["\226\131\150"] = "←", ["\226\131\161"] = "↔" }
--: is(MARKS, Map(String, String))
function MAKERS.acc(reader, tag)
	local mark = property(tag, "accPr", "chr") or "\204\130"
	return around("mover", { accent = "true" }, { part(reader, tag, "e"), token("mo", MARKS[mark] or mark, { stretchy = "false" }) })
end
function MAKERS.bar(reader, tag)
	if property(tag, "barPr", "pos") == "top" then return around("mover", { accent = "true" }, { part(reader, tag, "e"), token("mo", "‾", {}) }) end
	return around("munder", { accentunder = "true" }, { part(reader, tag, "e"), token("mo", "_", {}) })
end
function MAKERS.groupChr(reader, tag)
	local mark = token("mo", property(tag, "groupChrPr", "chr") or "⏟", { stretchy = "true" })
	if property(tag, "groupChrPr", "pos") == "top" then return around("mover", { accent = "true" }, { part(reader, tag, "e"), mark }) end
	return around("munder", { accentunder = "true" }, { part(reader, tag, "e"), mark })
end
function MAKERS.m(reader, tag)
	local rows = {}
	--: is(rows, List(Element))
	for r, line in ipairs(tags.children(tag, "mr")) do
		local cells = {}
		--: is(cells, List(Element))
		for c, one in ipairs(tags.children(line, "e")) do cells[c] = around("mtd", {}, reader.content(reader, one)) end
		rows[r] = around("mtr", {}, cells)
	end
	return around("mtable", {}, rows)
end
function MAKERS.eqArr(reader, tag)
	local rows = {}
	--: is(rows, List(Element))
	for r, one in ipairs(tags.children(tag, "e")) do rows[r] = around("mtr", {}, { around("mtd", { style = "text-align: left; padding-left: 0; padding-right: 0" }, reader.content(reader, one)) }) end
	return around("mtable", { displaystyle = "true" }, rows)
end
function MAKERS.box(reader, tag) return part(reader, tag, "e") end
function MAKERS.borderBox(reader, tag)
	return around("mtable", { displaystyle = "true" }, { around("mtr", {}, { around("mtd", { style = "border: 0.05em solid; padding: 0.3em 0.3em" }, { part(reader, tag, "e") }) }) })
end
function MAKERS.phant(reader, tag)
	local shown = property(tag, "phantPr", "show")
	return shown == "0" and around("mphantom", {}, { part(reader, tag, "e") }) or part(reader, tag, "e")
end
MAKERS.oMath = function(reader, tag) return around("mrow", {}, reader.content(reader, tag)) end

local function content(reader, tag)
	--: is(reader, Reader); is(tag, Tag)
	local out = {}
	--: is(out, List(Element))
	for _, node in ipairs(tag.nodes) do
		if node.is == "element" then
			local name, make = node.name, MAKERS[node.name]
			if name == "r" and node.prefix ~= "w" then run(reader, node, out)
			elseif make then out[#out + 1] = make(reader, node)
			-- What was changed, and by whom, has the formula in it; bookmarks and what ends in "Pr" have none.
			elseif name == "ins" or name == "smartTag" or name == "sdt" or name == "sdtContent" or name == "hyperlink" then
				for _, one in ipairs(content(reader, node)) do out[#out + 1] = one end
			elseif node.prefix == "m" and not name:find("Pr$") and not reader.problem then reader.problem = "<m:" .. name .. ">" end
		else continue end
	end
	return out
end
--: is_function(content, { Reader, Tag }, { List(Element) })

function M.read(source)
	--: is(source, String)
	local root, why = tags.read(source, false, false)
	if not root then return nil, why end
	local reader = { source = source, problem = nil, content = content }
	--: is(reader, Reader)
	local alone = tags.child(root, "oMathPara")
	local nodes = content(reader, alone or root)
	local problem = reader.problem
	if problem then return nil, problem end
	return around("math", alone and { display = "block" } or {}, nodes)
end
--: is_function(M.read, { String }, { Optional(Element), Optional(String) })

return M
