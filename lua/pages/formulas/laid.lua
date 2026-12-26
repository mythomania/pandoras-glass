-- A formula laid out: where each letter and line of a MathML tree goes, by MathML Core (https://w3c.github.io/mathml-core/) and, where that leaves something open or browsers do otherwise, as
-- Chromium's third_party/blink/renderer/core/layout/mathml does it.
--
--   laid.laid(element, options) -> Laid. element: a <math> of pages.tree. What of it isn't known is laid out as <mrow> is, and formulas.outside names it
local display = require("draw.list")
local font = require("pages.formulas.font")
local fonts = require("text.fonts")
local harfbuzz = require("text.harfbuzz")
local layouts = require("text.layout")
local letters = require("pages.formulas.letters")
local mathml = require("pages.formulas.mathml")
local operators = require("pages.formulas.operators")
local shapes = require("draw.shape")
local trees = require("pages.tree")
local utf8 = require("unicode.utf8")

--: local DisplayList = display.DisplayList
--: local Element = trees.Element
--: local Face = fonts.Face
--: local Fonts = layouts.Fonts
--: local Metrics = font.Metrics
--: local Contour = harfbuzz.Contour
--: extends(layouts.Layout, display.Layout)

local M = {}

local max, min, huge = math.max, math.min, math.huge

-- fonts: those for a weight (400: regular), upright or italic. Formulas are laid out by the first of the regular ones. size: of the text around it. is_display: whether it stands alone; nil: as <math display> says.
--: Options = { fonts = Function({ Number, Boolean }, { Fonts }), size = Number, is_display = Optional(Boolean) }
-- Where the box of an element is from the beginning of the formula's baseline, y to the baseline of the box.
--: Placed = { element = Element, x = Number, y = Number, w = Number, ascent = Number, descent = Number }
-- draw: x, y: of the beginning of its baseline. text: what a screen reader says. places: of every element that is laid out, outer ones first.
--: Laid = { w = Number, ascent = Number, descent = Number, draw = Function({ DisplayList, Number, Number, Number }, {}), text = String, places = List(Placed) }

-- What is drawn, from the beginning of a baseline, y down. color: nil: that of the formula.
--: Word = { is = "word", layout = layouts.Layout, x = Number, y = Number, color = Optional(Number) }
--: Bar = { is = "bar", x = Number, y = Number, w = Number, h = Number, color = Optional(Number) }
-- A glyph: across, down: pixels per font unit.
--: Glyph = { gid = Number, x = Number, y = Number, across = Number, down = Number }
--: Glyphs = { is = "glyphs", face = Face, list = List(Glyph), x = Number, y = Number, color = Optional(Number) }
--: Lines = { is = "lines", points = List(Number), t = Number, color = Optional(Number) }
--: Piece = OneOf(Word, Bar, Glyphs, Lines)
-- italics: how far its top leans out to the right.
--: Box = { w = Number, ascent = Number, descent = Number, italics = Number, pieces = List(Piece), inner = List(Inner), element = Optional(Element), color = Optional(Number) }
--: Inner = { box = Box, x = Number, y = Number }

-- What elements inherit. depth: how deep in scripts; is_cramped: superscripts are raised less.
--: Style = { size = Number, depth = Number, is_display = Boolean, is_cramped = Boolean, is_hidden = Boolean, color = Optional(Number) }

-- What an operator is to be as large as: up and down from the baseline, or from left to right.
--: Upright = { is = "upright", ascent = Number, descent = Number }
--: Across = { is = "across", w = Number }
--: Target = OneOf(Upright, Across)

--: Operator = { element = Element, text = String, cp = Optional(Number), is_stretchy = Boolean, is_symmetric = Boolean, is_large = Boolean, has_movable_limits = Boolean, is_across = Boolean, left = Number, right = Number }
-- What a glyph or several are as large as. advance: how wide they are; list: from their left and baseline.
--: Stretched = { list = List(Glyph), advance = Number, ascent = Number, descent = Number, italics = Number }

--: Work = { options = Options, face = Face, metrics = Metrics, units = Number, by_face = Map(String, Fonts), cores = Map(Element, OneOf(Operator, Boolean)), sizes = Map(Element, Number), deep = Number }

-- MathML Core, 3.2.4 and 3.3.
local GROUPS = { mrow = true, mstyle = true, mphantom = true, merror = true, maction = true, semantics = true, none = true, mprescripts = true, mpadded = true }
--: is(GROUPS, Set(String))
local SCRIPTED = { msub = true, msup = true, msubsup = true, mmultiscripts = true, munder = true, mover = true, munderover = true }
--: is(SCRIPTED, Set(String))

-- The elements in one that are laid out.
local function shown(element)
	--: is(element, Element)
	local out, index = {}, 0
	--: is(out, List(Element))
	for _, node in ipairs(element.nodes) do
		if node.is == "element" then
			index = index + 1
			if mathml.is_shown(element.name, index) and node.name ~= "annotation" and node.name ~= "annotation-xml" then out[#out + 1] = node end
		else continue end
	end
	return out
end
--: is_function(shown, { Element }, { List(Element) })

-- The text of a token. White space at its ends is none, and any other is one space; a no-break space is a letter.
local function text_of(element)
	--: is(element, Element)
	local text = trees.words(element):gsub("[ \t\r\n\f]+", " ")
	return text:match("^ ?(.-) ?$") or ""
end
--: is_function(text_of, { Element }, { String })

-- Operators ------------------------------------------------------------------------------

local function spacing(work, element, name, eighteenths)
	--: is(work, Work); is(element, Element); is(name, String); is(eighteenths, Number)
	local size = work.sizes[element] or work.options.size
	local said, whole = mathml.value(element, name), eighteenths / 18 * size
	local length = said and mathml.length(said)
	return max(0, length and mathml.pixels(length, size, work.metrics.x_height * size / work.units, whole) or whole)
end
--: is_function(spacing, { Work, Element, String, Number }, { Number })

local function operator_of(element)
	--: is(element, Element)
	local text, form, is_said = text_of(element), "infix", false
	local said = mathml.value(element, "form")
	if said then form, is_said = said, true
	else
		local before, after = false, false
		local parent = element.parent
		for i, node in ipairs(parent and parent.nodes or {}) do
			if node.is == "element" and node ~= element then
				if i < element.index then before = true else after = true end
			else continue end
		end
		if after and not before then form = "prefix" elseif before and not after then form = "postfix" end
	end
	local own = operators.properties(text, form, is_said)
	local cps = utf8.decode(text)
	local cp = #cps == 1 and cps[1] or nil
	local function is(name, usual)
		--: is(name, String); is(usual, Boolean)
		local value = mathml.is_true(element, name)
		if value == nil then return usual end
		return value
	end
	--: is_function(is, { String, Boolean }, { Boolean })
	local operator = { element = element, text = text, cp = cp, is_stretchy = is("stretchy", own.is_stretchy), is_symmetric = is("symmetric", own.is_symmetric), is_large = is("largeop", own.is_large),
		has_movable_limits = is("movablelimits", own.has_movable_limits), is_across = cp ~= nil and operators.is_across(cp), left = own.left, right = own.right }
	--: is(operator, Operator)
	return operator
end
--: is_function(operator_of, { Element }, { Operator })

local function is_space_like(element)
	--: is(element, Element)
	if element.name == "mtext" or element.name == "mspace" then return true end
	if not GROUPS[element.name] then return false end
	for _, one in ipairs(shown(element)) do
		if not is_space_like(one) then return false end
	end
	return true
end
--: is_function(is_space_like, { Element }, { Boolean })

local core_of

-- The operator that elements in a row are, if it is all that is in it but for space.
local function core_among(work, elements)
	--: is(work, Work); is(elements, List(Element))
	local core = nil
	--: is(core, Optional(Operator))
	for _, one in ipairs(elements) do
		if not is_space_like(one) then
			if core then return nil end
			core = core_of(work, one)
			if not core then return nil end
		end
	end
	return core
end
--: is_function(core_among, { Work, List(Element) }, { Optional(Operator) })

-- MathML Core, 3.2.4.2: the operator that an element is, with scripts or in groups; nil if it isn't one.
function core_of(work, element)
	--: is(work, Work); is(element, Element)
	local before = work.cores[element]
	if before ~= nil then
		if type(before) == "boolean" then return nil end
		return before
	end
	local core = nil
	--: is(core, Optional(Operator))
	if element.name == "mo" then core = operator_of(element)
	elseif SCRIPTED[element.name] or element.name == "mfrac" then
		local first = shown(element)[1]
		if first then core = core_of(work, first) end
	elseif GROUPS[element.name] then core = core_among(work, shown(element)) end
	work.cores[element] = core or false
	return core
end
--: is_function(core_of, { Work, Element }, { Optional(Operator) })

local function stretches(work, element, is_across)
	--: is(work, Work); is(element, Element); is(is_across, Boolean)
	local core = core_of(work, element)
	return core ~= nil and core.is_stretchy and core.is_across == is_across
end
--: is_function(stretches, { Work, Element, Boolean }, { Boolean })

-- Glyphs ------------------------------------------------------------------------------

-- A constant of the font in pixels, or what is usual without one.
local function constant(work, style, name, usual)
	--: is(work, Work); is(style, Style); is(name, String); is(usual, Number)
	local value = work.metrics.constants[name]
	return value and value * style.size / work.units or usual
end
--: is_function(constant, { Work, Style, String, Number }, { Number })

local function x_height(work, style)
	--: is(work, Work); is(style, Style)
	return work.metrics.x_height * style.size / work.units
end
--: is_function(x_height, { Work, Style }, { Number })

local function axis(work, style)
	--: is(work, Work); is(style, Style)
	return constant(work, style, "axis_height", x_height(work, style) / 2)
end
--: is_function(axis, { Work, Style }, { Number })

-- What lines are as thick as without a font that says so.
local function thickness(style)
	--: is(style, Style)
	return 0.05 * style.size
end
--: is_function(thickness, { Style }, { Number })

-- MathML Core, 5.3: a glyph put together from parts, at least as large as target if it can be.
local function assembled(work, gid, unit, target, is_across)
	--: is(work, Work); is(gid, Number); is(unit, Number); is(target, Number); is(is_across, Boolean)
	local parts = work.metrics:parts(gid, is_across)
	if not parts then return nil end
	local list, count = parts.list, #parts.list
	local least, most = parts.overlap, huge
	local fixed, repeated, fixed_count, repeated_count = 0, 0, 0, 0
	for i, part in ipairs(list) do
		if part.is_extender then repeated, repeated_count = repeated + part.advance, repeated_count + 1 else fixed, fixed_count = fixed + part.advance, fixed_count + 1 end
		if part.is_extender or i > 1 then most = min(most, part.from) end
		if part.is_extender or i < count then most = min(most, part.to) end
	end
	local gained = repeated - least * repeated_count
	if repeated_count == 0 or most < least or gained <= 0 then return nil end
	local wanted = target / unit
	-- No more than 1000 parts, however large.
	local times = min(max(0, math.ceil((wanted - fixed + least * (fixed_count - 1)) / gained)), math.floor(1000 / repeated_count))
	local all = fixed_count + times * repeated_count
	local overlap = most
	if all > 1 then overlap = max(least, min(most, (fixed + times * repeated - wanted) / (all - 1))) end
	local out, at = {}, 0
	--: is(out, List(Glyph))
	local low, high = huge, -huge
	for _, part in ipairs(list) do
		local box = layouts.glyph_ink(work.face, part.gid)
		if is_across then low, high = min(low, box.y0), max(high, box.y1) else low, high = min(low, box.x0), max(high, box.x1) end
		for _ = 1, part.is_extender and times or 1 do
			if is_across then out[#out + 1] = { gid = part.gid, x = (at - box.x0) * unit, y = 0, across = unit, down = unit }
			else out[#out + 1] = { gid = part.gid, x = 0, y = -(at - box.y0) * unit, across = unit, down = unit } end
			at = at + part.advance - overlap
		end
	end
	if #out == 0 or low > high then return nil end
	local length = (at + overlap) * unit
	local stretched = { list = out, advance = length, ascent = high * unit, descent = -low * unit, italics = parts.italics * unit }
	--: is(stretched, Stretched)
	if not is_across then
		for _, one in ipairs(out) do one.x = -low * unit end
		stretched.advance, stretched.ascent, stretched.descent = (high - low) * unit, length, 0
	end
	return stretched
end
--: is_function(assembled, { Work, Number, Number, Number, Boolean }, { Optional(Stretched) })

-- A glyph as large as target, or the largest that there is. A 64th of a pixel is no difference, as in browsers.
local function stretched(work, gid, size, target, is_across)
	--: is(work, Work); is(gid, Number); is(size, Number); is(target, Number); is(is_across, Boolean)
	local unit, metrics, last = size / work.units, work.metrics, nil
	--: is(last, Optional(Stretched))
	for _, one in ipairs(metrics:variants(gid, is_across)) do
		local box = layouts.glyph_ink(work.face, one)
		if box.x0 <= box.x1 then
			last = { list = { { gid = one, x = 0, y = 0, across = unit, down = unit } }, advance = metrics:advance(one) * unit, ascent = box.y1 * unit, descent = -box.y0 * unit, italics = metrics:italics(one) * unit }
			if (is_across and box.x1 - box.x0 or box.y1 - box.y0) * unit >= target - 1 / 64 then return last end
		end
	end
	local whole = assembled(work, gid, unit, target, is_across)
	if whole then return whole end
	local only = last and last.list[1]
	if not last or not only then return { list = {}, advance = 0, ascent = 0, descent = 0, italics = 0 } end
	if not metrics.has_table then
		-- Drawn larger in this direction, as nothing else can be.
		if is_across then
			local box = layouts.glyph_ink(work.face, gid)
			local by = target / ((box.x1 - box.x0) * unit)
			only.across, only.x = unit * by, -box.x0 * unit * by
			last.advance = target
		else
			local by = target / (last.ascent + last.descent)
			only.down, last.ascent, last.descent = unit * by, last.ascent * by, last.descent * by
		end
	end
	return last
end
--: is_function(stretched, { Work, Number, Number, Number, Boolean }, { Stretched })

-- MathML Core, 5.3: how wide an operator is that stretches up and down: as its widest size, however large it is.
local function widest(work, gid, size)
	--: is(work, Work); is(gid, Number); is(size, Number)
	local metrics = work.metrics
	local w, parts = 0, metrics:parts(gid, false)
	for _, one in ipairs(metrics:variants(gid, false)) do w = max(w, metrics:advance(one)) end
	if parts then
		for _, part in ipairs(parts.list) do w = max(w, metrics:advance(part.gid)) end
	end
	return w * size / work.units
end
--: is_function(widest, { Work, Number, Number }, { Number })

-- Boxes ------------------------------------------------------------------------------

local function new_box(w, ascent, descent)
	--: is(w, Number); is(ascent, Number); is(descent, Number)
	return { w = w, ascent = ascent, descent = descent, italics = 0, pieces = {}, inner = {}, element = nil, color = nil }
end
--: is_function(new_box, { Number, Number, Number }, { Box })

local function put(box, inner, x, y)
	--: is(box, Box); is(inner, Box); is(x, Number); is(y, Number)
	box.inner[#box.inner + 1] = { box = inner, x = x, y = y }
end
local function piece(box, style, one)
	--: is(box, Box); is(style, Style); is(one, Piece)
	if style.is_hidden then return end
	one.color = one.color or style.color
	box.pieces[#box.pieces + 1] = one
end

-- Styles ------------------------------------------------------------------------------

-- CSS Fonts 4, "math-depth": how large text at a depth is to that at 0.
local function scale(work, depth)
	--: is(work, Work); is(depth, Number)
	local constants = work.metrics.constants
	local first, second = constants.script_percent or 0, constants.script_script_percent or 0
	if depth <= 0 then return 0.71 ^ depth end
	if depth == 1 then return first > 0 and first / 100 or 0.71 end
	return (second > 0 and second / 100 or 0.5041) * 0.71 ^ (depth - 2)
end
--: is_function(scale, { Work, Number }, { Number })

local function deeper(work, style, by, keeps_size)
	--: is(work, Work); is(style, Style); is(by, Number); is(keeps_size, Boolean)
	local size = keeps_size and style.size or style.size * scale(work, style.depth + by) / scale(work, style.depth)
	local out = { size = size, depth = style.depth + by, is_display = false, is_cramped = style.is_cramped, is_hidden = style.is_hidden, color = style.color }
	--: is(out, Style)
	return out
end
--: is_function(deeper, { Work, Style, Number, Boolean }, { Style })

local function copied(style)
	--: is(style, Style)
	return { size = style.size, depth = style.depth, is_display = style.is_display, is_cramped = style.is_cramped, is_hidden = style.is_hidden, color = style.color }
end
--: is_function(copied, { Style }, { Style })

-- MathML Core, appendix A, the style sheet of browsers: the style of a child before its own attributes.
local function style_in(work, parent, style, index)
	--: is(work, Work); is(parent, Element); is(style, Style); is(index, Number)
	local name = parent.name
	if name == "mfrac" then
		local out = deeper(work, style, style.is_display and 0 or 1, false)
		if index == 2 then out.is_cramped = true end
		return out
	elseif name == "mroot" then return index > 1 and deeper(work, style, 2, false) or style
	elseif not SCRIPTED[name] then return style end
	local accent, under = false, false
	if name == "mover" or name == "munderover" then accent = mathml.is_true(parent, "accent") or false end
	if name == "munder" or name == "munderover" then under = mathml.is_true(parent, "accentunder") or false end
	if index == 1 then
		if not accent then return style end
		local out = copied(style)
		out.is_cramped = true
		return out
	end
	local out = deeper(work, style, 1, accent and (name == "mover" or index == 3) or under and index == 2)
	if (name == "msub" or name == "msubsup") and index == 2 then out.is_cramped = true
	elseif name == "mmultiscripts" then
		local place = 0
		for _, one in ipairs(shown(parent)) do
			place = place + 1
			if place >= index or one.name == "mprescripts" then break end
		end
		if index % 2 == (place < index and 1 or 0) then out.is_cramped = true end
	end
	return out
end
--: is_function(style_in, { Work, Element, Style, Number }, { Style })

-- The style of an element whose attributes and kind count, too.
local function style_of(work, element, inherited)
	--: is(work, Work); is(element, Element); is(inherited, Style)
	local style, name = inherited, element.name
	local display, level, size, color = mathml.is_true(element, "displaystyle"), mathml.value(element, "scriptlevel"), mathml.value(element, "mathsize"), mathml.value(element, "mathcolor")
	if display == nil and not level and not size and not color and name ~= "mtable" and name ~= "mphantom" and name ~= "msqrt" and name ~= "mroot" then return style end
	style = copied(style)
	if name == "mtable" then style.is_display = false end
	if name == "mphantom" then style.is_hidden = true end
	if name == "msqrt" or name == "mroot" then style.is_cramped = true end
	if display ~= nil then style.is_display = display end
	local number = level and tonumber(level)
	if level and number then
		local depth = level:find("^[+-]") and style.depth + number or number
		style.size, style.depth = style.size * scale(work, depth) / scale(work, style.depth), depth
	end
	local length = size and mathml.length(size)
	if length then style.size = max(0, mathml.pixels(length, inherited.size, x_height(work, inherited), inherited.size)) end
	if color == "transparent" then style.is_hidden = true elseif color then style.color = mathml.color(color) end
	return style
end
--: is_function(style_of, { Work, Element, Style }, { Style })

-- Layout ------------------------------------------------------------------------------

local lay

local function length_of(work, style, element, name, whole)
	--: is(work, Work); is(style, Style); is(element, Element); is(name, String); is(whole, Number)
	local said = mathml.value(element, name)
	local length = said and mathml.length(said)
	return length and mathml.pixels(length, style.size, x_height(work, style), whole)
end
--: is_function(length_of, { Work, Style, Element, String, Number }, { Optional(Number) })

-- MathML Core, 3.3.1.2: elements beside each other. is_root: they are all of the formula.
local function lay_row(work, elements, styles, target, is_root)
	--: is(work, Work); is(elements, List(Element)); is(styles, Function({ Number }, { Style })); is(target, Optional(Target)); is(is_root, Boolean)
	local has_space = is_root or not core_among(work, elements)
	local boxes = {}
	--: is(boxes, Map(Number, Box))
	local wanted = target
	--: is(wanted, Optional(Target))
	if not target then
		local ascent, descent, is_any = 0, 0, false
		for i, one in ipairs(elements) do
			if not stretches(work, one, false) then
				local box = lay(work, one, styles(i), nil)
				boxes[i] = box
				ascent, descent, is_any = max(ascent, box.ascent), max(descent, box.descent), true
			end
		end
		if not is_any then
			for i, one in ipairs(elements) do
				local box = lay(work, one, styles(i), { is = "upright", ascent = 0, descent = 0 })
				ascent, descent = max(ascent, box.ascent), max(descent, box.descent)
			end
		end
		wanted = { is = "upright", ascent = ascent, descent = descent }
	end
	local row, x = new_box(0, 0, 0), 0
	for i, one in ipairs(elements) do
		local box = boxes[i]
		if not box then
			local fits = wanted and stretches(work, one, wanted.is == "across")
			box = lay(work, one, styles(i), fits and wanted or nil)
		end
		local core = has_space and core_of(work, one)
		if core then x = x + spacing(work, core.element, "lspace", core.left) end
		put(row, box, x, 0)
		x = x + box.w
		if core then x = x + spacing(work, core.element, "rspace", core.right) end
		row.ascent, row.descent = max(row.ascent, box.ascent), max(row.descent, box.descent)
	end
	row.w = max(0, x)
	return row
end
--: is_function(lay_row, { Work, List(Element), Function({ Number }, { Style }), Optional(Target), Boolean }, { Box })

-- What is in an element as if it were in an <mrow> of its own.
local function lay_content(work, element, style, target)
	--: is(work, Work); is(element, Element); is(style, Style); is(target, Optional(Target))
	return lay_row(work, shown(element), function(index) return style_in(work, element, style, index) end, target, element.name == "math")
end
--: is_function(lay_content, { Work, Element, Style, Optional(Target) }, { Box })

local WEIGHTS = { bold = 700, normal = 400 }
--: is(WEIGHTS, Map(String, Number))

local function fonts_for(work, weight, is_italic)
	--: is(work, Work); is(weight, Number); is(is_italic, Boolean)
	local key = weight .. (is_italic and "i" or "")
	local list = work.by_face[key]
	if not list then
		list = work.options.fonts(weight, is_italic)
		work.by_face[key] = list
	end
	return list
end
--: is_function(fonts_for, { Work, Number, Boolean }, { Fonts })

-- Whether no font has one of its letters.
local function lacks(layout)
	--: is(layout, layouts.Layout)
	for _, line in ipairs(layout.lines) do
		for _, run in ipairs(line.runs) do
			for _, glyph in ipairs(run.glyphs) do
				if glyph.gid == 0 then return true end
			end
		end
	end
	return false
end
--: is_function(lacks, { layouts.Layout }, { Boolean })

-- MathML Core, 3.2.1.1: text of a token.
local function lay_text(work, element, style)
	--: is(work, Work); is(element, Element); is(style, Style)
	local text, box = text_of(element), new_box(0, 0, 0)
	if text == "" then return box end
	local said = mathml.style(element)
	local weight, is_italic = said["font-weight"] and (WEIGHTS[said["font-weight"]] or tonumber(said["font-weight"])) or 400, said["font-style"] == "italic"
	local variant, cps = mathml.value(element, "mathvariant"), utf8.decode(text)
	if not variant and element.name == "mi" and #cps == 1 then variant = "italic" end
	local out, is_missing, kind = {}, false, variant
	--: is(out, List(String))
	for i, cp in ipairs(cps) do
		local to = variant and letters.styled(cp, variant) or cp
		local _, is_letter = letters.plain(to)
		if is_letter and not work.face.font:glyph(to) then is_missing, kind = true, is_letter end
		out[i] = utf8.char(to)
	end
	local function without_style()
		for i, cp in ipairs(cps) do
			local plain = letters.plain(cp)
			out[i] = utf8.char(plain)
		end
	end
	--: is_function(without_style, {}, {})
	-- Bold and italic letters are in fonts of their own, if this one doesn't have them.
	local is_face = kind == "bold" or kind == "italic" or kind == "bold-italic"
	if is_missing and is_face then
		without_style()
		if kind ~= "italic" then weight = max(weight, 700) end
		if kind ~= "bold" then is_italic = true end
	end
	local layout = layouts.new(table.concat(out), { fonts = fonts_for(work, weight, is_italic), size = style.size, direction = nil, language = nil })
	-- All others may be in any font; if they are in none, how they are written is lost.
	if is_missing and not is_face and lacks(layout) then
		without_style()
		layout = layouts.new(table.concat(out), { fonts = fonts_for(work, weight, is_italic), size = style.size, direction = nil, language = nil })
	end
	local line = layout.lines[1]
	if not line then return box end
	local ascent, descent = -huge, -huge
	for _, run in ipairs(line.runs) do
		local unit = style.size / run.face.units
		for _, glyph in ipairs(run.glyphs) do
			local ink, shift = layouts.glyph_ink(run.face, glyph.gid), glyph.shift
			if ink.x0 <= ink.x1 then
				local down = shift and shift.y or 0
				ascent, descent = max(ascent, ink.y1 * unit - down), max(descent, -ink.y0 * unit + down)
			end
		end
	end
	box.w = layout:intrinsic_width()
	if ascent > -huge then box.ascent, box.descent = ascent, descent end
	piece(box, style, { is = "word", layout = layout, x = 0, y = -line.baseline })
	return box
end
--: is_function(lay_text, { Work, Element, Style }, { Box })

-- MathML Core, 3.2.4.3.
local function lay_operator(work, element, style, target)
	--: is(work, Work); is(element, Element); is(style, Style); is(target, Optional(Target))
	work.sizes[element] = style.size
	local core = core_of(work, element)
	local gid = core and core.cp and work.face.font:glyph(core.cp)
	if not core or not gid or not (core.is_stretchy or core.is_large and style.is_display) then return lay_text(work, element, style) end
	local middle = axis(work, style)
	local wanted, up, down, across, upright = 0, 0, 0, 0, nil
	--: is(upright, Optional(Upright))
	if target then
		if target.is == "across" then across = target.w else upright = target end
	end
	if not core.is_stretchy then wanted = constant(work, style, "display_operator_min_height", 1.4 * style.size)
	elseif core.is_across then
		wanted = across
	elseif upright then
		up, down = upright.ascent, upright.descent
		if core.is_symmetric then
			local half = max(up - middle, down + middle)
			up, down = half + middle, half - middle
		end
		local ink = layouts.glyph_ink(work.face, gid)
		local own = ink.x0 <= ink.x1 and (ink.y1 - ink.y0) * style.size / work.units or 0
		local least = max(0, length_of(work, style, element, "minsize", own) or own)
		local most = max(least, length_of(work, style, element, "maxsize", own) or huge)
		wanted = up + down
		local fits = wanted
		if wanted <= 0 then
			up, fits = least / 2 + middle, least
		elseif wanted < least or wanted > most then
			fits = wanted < least and least or most
			up = max(0, up - middle) * fits / wanted + middle
		end
		if fits ~= wanted then down = fits - up end
		wanted = fits
	end
	local glyphs = stretched(work, gid, style.size, wanted, core.is_across)
	local only = glyphs.list[1]
	if only and not work.metrics.has_table and not core.is_stretchy then
		-- Larger as a whole, not only higher.
		local by = only.down / only.across
		only.across, glyphs.advance = only.down, glyphs.advance * by
	end
	local lower = 0
	if core.is_stretchy and not core.is_across then lower = (glyphs.ascent - glyphs.descent - (up - down)) / 2
	elseif core.is_large and core.is_symmetric then lower = (glyphs.ascent - glyphs.descent) / 2 - middle end
	local w = glyphs.advance
	if core.is_stretchy then w = core.is_across and work.metrics:advance(gid) * style.size / work.units or widest(work, gid, style.size) end
	local box = new_box(w, glyphs.ascent - lower, glyphs.descent + lower)
	box.italics = glyphs.italics
	piece(box, style, { is = "glyphs", face = work.face, list = glyphs.list, x = (w - glyphs.advance) / 2, y = lower })
	return box
end
--: is_function(lay_operator, { Work, Element, Style, Optional(Target) }, { Box })

-- MathML Core, 3.3.2.
local function lay_fraction(work, element, style)
	--: is(work, Work); is(element, Element); is(style, Style)
	local kids = shown(element)
	local above, below = kids[1], kids[2]
	if not above or not below or #kids > 2 then return nil end
	local top, bottom = lay(work, above, style_in(work, element, style, 1), nil), lay(work, below, style_in(work, element, style, 2), nil)
	local usual = constant(work, style, "fraction_rule_thickness", thickness(style))
	local line, middle, is_display = max(0, length_of(work, style, element, "linethickness", usual) or usual), axis(work, style), style.is_display
	local up, down
	if line > 0 then
		local over = constant(work, style, is_display and "fraction_numerator_display_gap_min" or "fraction_numerator_gap_min", (is_display and 3 or 1) * thickness(style))
		local under = constant(work, style, is_display and "fraction_denominator_display_gap_min" or "fraction_denominator_gap_min", over)
		up = max(constant(work, style, is_display and "fraction_numerator_display_shift_up" or "fraction_numerator_shift_up", 0), middle + line / 2 + over + top.descent)
		down = max(constant(work, style, is_display and "fraction_denominator_display_shift_down" or "fraction_denominator_shift_down", 0), line / 2 + under + bottom.ascent - middle)
	else
		up, down = constant(work, style, is_display and "stack_top_display_shift_up" or "stack_top_shift_up", 0), constant(work, style, is_display and "stack_bottom_display_shift_down" or "stack_bottom_shift_down", 0)
		local lacks = constant(work, style, is_display and "stack_display_gap_min" or "stack_gap_min", (is_display and 7 or 3) * thickness(style)) - (down - bottom.ascent + up - top.descent)
		if lacks > 0 then up, down = up + lacks / 2, down + lacks / 2 end
	end
	-- Browsers keep a pixel at each side, so that two fractions beside each other don't have one line.
	local w = max(top.w, bottom.w)
	local box = new_box(w + 2, max(0, up + top.ascent, bottom.ascent - down), max(0, top.descent - up, down + bottom.descent))
	put(box, top, 1 + (w - top.w) / 2, -up)
	put(box, bottom, 1 + (w - bottom.w) / 2, down)
	if line > 0 then piece(box, style, { is = "bar", x = 1, y = -middle - line / 2, w = w, h = line }) end
	return box
end
--: is_function(lay_fraction, { Work, Element, Style }, { Optional(Box) })

-- MathML Core, 3.3.3.
local function lay_radical(work, element, style)
	--: is(work, Work); is(element, Element); is(style, Style)
	local base, index = nil, nil
	--: is(base, Optional(Box)); is(index, Optional(Box))
	if element.name == "msqrt" then base = lay_content(work, element, style, nil)
	else
		local kids = shown(element)
		local first, second = kids[1], kids[2]
		if not first or not second or #kids > 2 then return nil end
		base, index = lay(work, first, style_in(work, element, style, 1), nil), lay(work, second, style_in(work, element, style, 2), nil)
	end
	local usual = thickness(style)
	local line = constant(work, style, "radical_rule_thickness", usual)
	local gap = constant(work, style, style.is_display and "radical_display_vertical_gap" or "radical_vertical_gap", style.is_display and usual + x_height(work, style) / 4 or 5 * usual / 4)
	local above = constant(work, style, "radical_extra_ascender", line)
	local before, after = 0, 0
	if index then
		before = max(0, constant(work, style, "radical_kern_before_degree", 5 / 18 * style.size))
		after = max(-index.w, constant(work, style, "radical_kern_after_degree", -10 / 18 * style.size))
	end
	local target = base.ascent + base.descent + gap + line
	local gid = work.metrics.has_table and work.face.font:glyph(0x221A)
	-- Without a font for it, it is drawn as lines.
	local sign = gid and stretched(work, gid, style.size, target, false) or { list = {}, advance = 0.6 * style.size, ascent = target, descent = 0, italics = 0 }
	--: is(sign, Stretched)
	local high = sign.ascent + sign.descent
	local ascent = base.ascent + gap + line + above
	local descent = max(base.descent, high + above - ascent)
	local raised = (work.metrics.constants.radical_degree_bottom_raise_percent or 60) / 100 * high
	if index then
		ascent = max(ascent, -descent + raised + index.descent + index.ascent)
		descent = max(descent, descent - raised + index.descent + index.ascent)
	end
	local left = (index and index.w or 0) + before + after
	local box = new_box(left + (gid and widest(work, gid, style.size) or sign.advance) + base.w, ascent, descent)
	put(box, base, left + sign.advance, 0)
	if index then put(box, index, before, descent - raised - index.descent) end
	local top = -(base.ascent + gap + line)
	if gid then piece(box, style, { is = "glyphs", face = work.face, list = sign.list, x = left, y = top + sign.ascent })
	else
		local em, foot = style.size, top + high
		local half = line / 2
		piece(box, style, { is = "lines", points = { left + 0.05 * em, foot - 0.32 * em, left + 0.17 * em, foot - 0.4 * em, left + 0.32 * em, foot - half, left + 0.6 * em, top + half }, t = line })
	end
	piece(box, style, { is = "bar", x = left + sign.advance, y = top, w = base.w, h = line })
	return box
end
--: is_function(lay_radical, { Work, Element, Style }, { Optional(Box) })

--: Pair = { sub = Optional(Box), sup = Optional(Box) }

-- MathML Core, 3.4.1. pairs: after the base; before: those before it.
local function lay_scripts(work, style, base, pairs_after, pairs_before)
	--: is(work, Work); is(style, Style); is(base, Box); is(pairs_after, List(Pair)); is(pairs_before, List(Pair))
	local ex, size = x_height(work, style), style.size
	local top_max, bottom_min, gap_min = constant(work, style, "subscript_top_max", 4 * ex / 5), constant(work, style, "superscript_bottom_min", ex / 4), constant(work, style, "sub_superscript_gap_min", size / 5)
	local bottom_max = constant(work, style, "superscript_bottom_max_with_subscript", 4 * ex / 5)
	local least_down = max(constant(work, style, "subscript_shift_down", ex / 3), base.descent + constant(work, style, "subscript_baseline_drop_min", ex / 2))
	local least_up = max(constant(work, style, style.is_cramped and "superscript_shift_up_cramped" or "superscript_shift_up", ex), base.ascent - constant(work, style, "superscript_baseline_drop_max", ex / 2))
	local down, up = 0, 0
	-- One that stands alone may be wholly above the baseline of its own, as a minus is.
	local only = pairs_after[1]
	local least = only and not (only.sub and only.sup) and -huge or 0
	local ascent, descent, after = least, least, constant(work, style, "space_after_script", size / 5)
	for _, list in ipairs({ pairs_after, pairs_before }) do
		for _, pair in ipairs(list) do
			local sub, sup, lower, higher = pair.sub, pair.sup, 0, 0
			if sub then lower, descent = max(least_down, sub.ascent - top_max), max(descent, sub.descent) end
			if sup then higher, ascent = max(least_up, bottom_min + sup.descent), max(ascent, sup.ascent) end
			if sub and sup then
				local gap = lower - sub.ascent + higher - sup.descent
				if gap < gap_min then
					local more = min(bottom_max - (higher - sup.descent), gap_min - gap)
					if more > 0 then higher, gap = higher + more, gap + more end
					if gap < gap_min then lower = lower + gap_min - gap end
				end
			end
			down, up = max(down, lower), max(up, higher)
		end
	end
	local box, x = new_box(0, max(0, base.ascent, ascent + up), max(0, base.descent, descent + down)), 0
	for _, pair in ipairs(pairs_before) do
		local sub, sup = pair.sub, pair.sup
		x = x + after + max(sub and sub.w or 0, sup and sup.w or 0)
		if sub then put(box, sub, x - sub.w, down) end
		if sup then put(box, sup, x - sup.w, -up) end
	end
	put(box, base, x, 0)
	x = x + base.w
	local leans = min(base.w, base.italics)
	for _, pair in ipairs(pairs_after) do
		local sub, sup = pair.sub, pair.sup
		if sub then put(box, sub, max(0, x - leans), down) end
		if sup then put(box, sup, x, -up) end
		x = x + after + max(sub and sub.w or 0, sup and sup.w or 0)
	end
	box.w = x
	return box
end
--: is_function(lay_scripts, { Work, Style, Box, List(Pair), List(Pair) }, { Box })

-- MathML Core, 3.4.2.
local function lay_limits(work, element, style, target)
	--: is(work, Work); is(element, Element); is(style, Style); is(target, Optional(Target))
	local kids, name = shown(element), element.name
	local first = kids[1]
	if not first or #kids ~= (name == "munderover" and 3 or 2) then return nil end
	local core = core_of(work, first)
	-- What is above or below may stretch as wide as the others, and so may the base.
	local wide, is_any, boxes = 0, false, {}
	--: is(boxes, Map(Number, Box))
	for i, one in ipairs(kids) do
		if not stretches(work, one, true) then
			-- One that is to be as high as what is beside the formula, is laid out by that alone.
			local box = lay(work, one, style_in(work, element, style, i), i == 1 and target and target.is == "upright" and stretches(work, one, false) and target or nil)
			boxes[i] = box
			wide, is_any = max(wide, box.w), true
		end
	end
	if not is_any then
		for i, one in ipairs(kids) do
			if i > 1 or not target then wide = max(wide, lay(work, one, style_in(work, element, style, i), { is = "across", w = 0 }).w) end
		end
	end
	for i, one in ipairs(kids) do
		if not boxes[i] then
			local w = i == 1 and target and target.is == "across" and target.w or wide
			boxes[i] = lay(work, one, style_in(work, element, style, i), { is = "across", w = w })
		end
	end
	local base, under, over = boxes[1], name ~= "mover" and boxes[2] or nil, name == "mover" and boxes[2] or name == "munderover" and boxes[3] or nil
	if not base then return nil end
	local usual, is_large, is_wide = thickness(style), core ~= nil and core.is_large, core ~= nil and core.is_stretchy and core.is_across
	local box, w = new_box(0, base.ascent, base.descent), max(base.w, under and under.w or 0, over and over.w or 0)
	if over then
		local bottom, extra = 0, 0
		if is_large or is_wide then
			bottom = max(over.descent + constant(work, style, is_large and "upper_limit_gap_min" or "stretch_stack_gap_above_min", 0), constant(work, style, is_large and "upper_limit_baseline_rise_min" or "stretch_stack_top_shift_up", 0))
		else
			extra = constant(work, style, "overbar_extra_ascender", usual)
			if mathml.is_true(element, "accent") then bottom = over.descent + max(0, constant(work, style, "accent_base_height", x_height(work, style) / 2) - base.ascent)
			else bottom = over.descent + constant(work, style, "overbar_vertical_gap", 3 * usual) end
		end
		put(box, over, (w - over.w) / 2, -(base.ascent + bottom))
		box.ascent = base.ascent + bottom + over.ascent + extra
	end
	put(box, base, (w - base.w) / 2, 0)
	if under then
		local gap, extra = 0, 0
		if is_large or is_wide then
			gap = max(constant(work, style, is_large and "lower_limit_gap_min" or "stretch_stack_gap_below_min", 0), constant(work, style, is_large and "lower_limit_baseline_drop_min" or "stretch_stack_bottom_shift_down", 0) - under.ascent)
		else
			extra = constant(work, style, "underbar_extra_descender", usual)
			if not mathml.is_true(element, "accentunder") then gap = constant(work, style, "underbar_vertical_gap", 3 * usual) end
		end
		put(box, under, (w - under.w) / 2, base.descent + gap + under.ascent)
		box.descent = base.descent + gap + under.ascent + under.descent + extra
	end
	box.w, box.ascent, box.descent = w, max(0, box.ascent), max(0, box.descent)
	return box
end
--: is_function(lay_limits, { Work, Element, Style, Optional(Target) }, { Optional(Box) })

local function lay_scripted(work, element, style, target)
	--: is(work, Work); is(element, Element); is(style, Style); is(target, Optional(Target))
	local kids, name = shown(element), element.name
	local first = kids[1]
	if not first or first.name == "mprescripts" then return nil end
	if name == "munder" or name == "mover" or name == "munderover" then
		local core = core_of(work, first)
		if style.is_display or not core or not core.has_movable_limits then return lay_limits(work, element, style, target) end
	end
	if name ~= "mmultiscripts" and #kids ~= ((name == "msubsup" or name == "munderover") and 3 or 2) then return nil end
	local after, before = {}, {}
	--: is(after, List(Pair)); is(before, List(Pair))
	local function at(index)
		--: is(index, Number)
		local one = kids[index]
		return one and lay(work, one, style_in(work, element, style, index), nil)
	end
	--: is_function(at, { Number }, { Optional(Box) })
	if name == "msub" or name == "munder" then after[1] = { sub = at(2) }
	elseif name == "msup" or name == "mover" then after[1] = { sup = at(2) }
	elseif name ~= "mmultiscripts" then after[1] = { sub = at(2), sup = at(3) }
	else
		local list, i = after, 2
		while i <= #kids do
			local one = kids[i]
			if one and one.name == "mprescripts" then
				if list == before then return nil end
				list, i = before, i + 1
			else
				local next_one = kids[i + 1]
				if not next_one or next_one.name == "mprescripts" then return nil end
				list[#list + 1] = { sub = at(i), sup = at(i + 1) }
				i = i + 2
			end
		end
	end
	return lay_scripts(work, style, lay(work, first, style_in(work, element, style, 1), nil), after, before)
end
--: is_function(lay_scripted, { Work, Element, Style, Optional(Target) }, { Optional(Box) })

--: Cell = { box = Box, side = String, top = Number, right = Number, bottom = Number, left = Number, lines = Map(String, Number), colors = Map(String, Number) }

-- The nth of a list of words, or the last.
local function nth(text, index)
	--: is(text, Optional(String)); is(index, Number)
	local last, count = nil, 0
	--: is(last, Optional(String))
	for one in (text or ""):gmatch("%S+") do
		count = count + 1
		if count <= index then last = one end
	end
	return last
end
--: is_function(nth, { Optional(String), Number }, { Optional(String) })

local function lay_cell(work, element, style, side)
	--: is(work, Work); is(element, Element); is(style, Style); is(side, Optional(String))
	local own, said = style_of(work, element, style), element.name == "mtd" and mathml.style(element) or {}
	--: is(said, Map(String, String))
	local em, ex = own.size, x_height(work, own)
	local function padding(name, usual)
		--: is(name, String); is(usual, Number)
		local length = mathml.length(said["padding-" .. name] or "")
		return length and mathml.pixels(length, em, ex, 0) or usual
	end
	--: is_function(padding, { String, Number }, { Number })
	local box = element.name == "mtd" and lay_content(work, element, own, nil) or lay(work, element, style, nil)
	local cell = { box = box, side = said["text-align"] or side or "center", top = padding("top", ex / 2), right = padding("right", 0.4 * em), bottom = padding("bottom", ex / 2), left = padding("left", 0.4 * em),
		lines = {}, colors = {} }
	--: is(cell, Cell)
	for _, name in ipairs({ "top", "right", "bottom", "left" }) do
		local width, color = (said["border-" .. name] or ""):match("^(%S+)%s+solid%s*(.*)$")
		local length = width and mathml.length(width)
		if length then
			-- CSS: a border has whole pixels, and one at least.
			local pixels = mathml.pixels(length, em, ex, 0)
			cell.lines[name] = pixels > 0 and max(1, math.floor(pixels)) or 0
			cell.colors[name] = mathml.color(color or "")
		end
	end
	return cell
end
--: is_function(lay_cell, { Work, Element, Style, Optional(String) }, { Cell })

-- MathML Core, 3.5: a table as CSS lays them out, its middle on the axis.
local function lay_table(work, element, style)
	--: is(work, Work); is(element, Element); is(style, Style)
	local rows, widths = {}, {}
	--: is(rows, List(List(Cell))); is(widths, List(Number))
	for r, one in ipairs(shown(element)) do
		local cells = {}
		--: is(cells, List(Cell))
		local is_row = one.name == "mtr"
		local own, sides = style_of(work, one, style), is_row and mathml.value(one, "columnalign") or mathml.value(element, "columnalign")
		local kids = is_row and shown(one) or { one }
		for c, kid in ipairs(kids) do
			local cell = lay_cell(work, kid, own, kid.name == "mtd" and mathml.value(kid, "columnalign") or nth(sides, c))
			cells[c] = cell
			widths[c] = max(widths[c] or 0, cell.box.w + cell.left + cell.right + (cell.lines.left or 0) + (cell.lines.right or 0))
		end
		rows[r] = cells
	end
	local box, y = new_box(0, 0, 0), 0
	for _, w in ipairs(widths) do box.w = box.w + w end
	for r, cells in ipairs(rows) do
		local ascent, descent = 0, 0
		for _, cell in ipairs(cells) do
			ascent, descent = max(ascent, cell.box.ascent + cell.top + (cell.lines.top or 0)), max(descent, cell.box.descent + cell.bottom + (cell.lines.bottom or 0))
		end
		local x = 0
		for c, cell in ipairs(cells) do
			local w, lines = widths[c] or 0, cell.lines
			local left, right = lines.left or 0, lines.right or 0
			local room = w - cell.box.w - cell.left - cell.right - left - right
			put(box, cell.box, x + left + cell.left + (cell.side == "left" and 0 or cell.side == "right" and room or room / 2), y + ascent)
			local high = ascent + descent
			if left > 0 then piece(box, style, { is = "bar", x = x, y = y, w = left, h = high, color = cell.colors.left }) end
			if right > 0 then piece(box, style, { is = "bar", x = x + w - right, y = y, w = right, h = high, color = cell.colors.right }) end
			if (lines.top or 0) > 0 then piece(box, style, { is = "bar", x = x, y = y, w = w, h = lines.top or 0, color = cell.colors.top }) end
			if (lines.bottom or 0) > 0 then piece(box, style, { is = "bar", x = x, y = y + high - (lines.bottom or 0), w = w, h = lines.bottom or 0, color = cell.colors.bottom }) end
			x = x + w
		end
		y = y + ascent + descent
	end
	-- From its top to its baseline.
	local up = y / 2 + axis(work, style)
	box.ascent, box.descent = up, y - up
	for _, one in ipairs(box.inner) do one.y = one.y - up end
	for _, one in ipairs(box.pieces) do
		if one.is == "bar" then one.y = one.y - up else continue end
	end
	return box
end
--: is_function(lay_table, { Work, Element, Style }, { Box })

local function lay_space(work, element, style)
	--: is(work, Work); is(element, Element); is(style, Style)
	local up = max(0, length_of(work, style, element, "height", 0) or 0)
	local margin = mathml.length(mathml.style(element)["margin-left"] or "")
	return new_box(max(0, length_of(work, style, element, "width", 0) or 0) + (margin and mathml.pixels(margin, style.size, x_height(work, style), 0) or 0), up, max(0, length_of(work, style, element, "depth", 0) or 0))
end
--: is_function(lay_space, { Work, Element, Style }, { Box })

-- MathML Core, 3.3.6.
local function lay_padded(work, element, style)
	--: is(work, Work); is(element, Element); is(style, Style)
	local content = lay_content(work, element, style, nil)
	local function said(name)
		--: is(name, String)
		local length = length_of(work, style, element, name, 0)
		return length and length >= 0 and length or nil
	end
	--: is_function(said, { String }, { Optional(Number) })
	local box = new_box(said("width") or content.w, said("height") or content.ascent, said("depth") or content.descent)
	put(box, content, said("lspace") or 0, -(length_of(work, style, element, "voffset", 0) or 0))
	return box
end
--: is_function(lay_padded, { Work, Element, Style }, { Box })

-- target: only for what stretches in that direction.
function lay(work, element, inherited, target)
	--: is(work, Work); is(element, Element); is(inherited, Style); is(target, Optional(Target))
	local style, name = style_of(work, element, inherited), element.name
	if work.deep >= mathml.DEEPEST then return new_box(0, 0, 0) end
	work.deep = work.deep + 1
	local box = nil
	--: is(box, Optional(Box))
	if name == "mo" then box = lay_operator(work, element, style, target)
	elseif mathml.is_token(name) or not mathml.is_known(name) and #shown(element) == 0 then box = lay_text(work, element, style)
	elseif name == "mspace" then box = lay_space(work, element, style)
	elseif name == "mpadded" then box = lay_padded(work, element, style)
	elseif name == "mfrac" then box = lay_fraction(work, element, style)
	elseif name == "msqrt" or name == "mroot" then box = lay_radical(work, element, style)
	elseif name == "mtable" then box = lay_table(work, element, style)
	elseif SCRIPTED[name] then box = lay_scripted(work, element, style, target) end
	-- Core: an element with too many or too few in it is laid out as <mrow> is.
	box = box or lay_content(work, element, style, target)
	work.deep = work.deep - 1
	local behind = mathml.value(element, "mathbackground")
	if name == "merror" then
		-- The style sheet of browsers: border: 1px solid red; background-color: lightYellow.
		local around = new_box(box.w + 2, box.ascent + 1, box.descent + 1)
		put(around, box, 1, 0)
		around.color = 0xFFFFFFE0
		local red, high = 0xFFFF0000, box.ascent + box.descent
		piece(around, style, { is = "bar", x = 0, y = -around.ascent, w = around.w, h = 1, color = red })
		piece(around, style, { is = "bar", x = 0, y = box.descent, w = around.w, h = 1, color = red })
		piece(around, style, { is = "bar", x = 0, y = -box.ascent, w = 1, h = high, color = red })
		piece(around, style, { is = "bar", x = around.w - 1, y = -box.ascent, w = 1, h = high, color = red })
		box = around
	end
	if behind and behind ~= "transparent" and not style.is_hidden then box.color = mathml.color(behind) end
	box.element = element
	return box
end
--: is_function(lay, { Work, Element, Style, Optional(Target) }, { Box })

-- What is seen ------------------------------------------------------------------------------

-- Adds a glyph's outline to a path. across, down: pixels per font unit; x, y: of its origin.
local function add_glyph(path, face, gid, x, y, across, down)
	--: is(path, List(Contour)); is(face, Face); is(gid, Number); is(x, Number); is(y, Number); is(across, Number); is(down, Number)
	for _, contour in ipairs(face.font:outline(gid) or {}) do
		local out = {}
		--: is(out, Contour)
		for i, p in ipairs(contour) do out[i] = { x + p[1] * across, y - p[2] * down, p[3] } end
		path[#path + 1] = out
	end
end

--: Drawn = { piece = Piece, x = Number, y = Number }

-- What a screen reader can say of a formula that nobody wrote a text for: its tokens, one after the other.
local function plain(element)
	--: is(element, Element)
	local out = {}
	--: is(out, List(String))
	local function look(one)
		--: is(one, Element)
		if mathml.is_token(one.name) then
			local text = text_of(one)
			-- Invisible operators, 0x2061 to 0x2064.
			if text ~= "" and not text:find("^\226\129[\161-\164]$") then out[#out + 1] = text end
			return
		end
		for _, kid in ipairs(shown(one)) do look(kid) end
	end
	--: is_function(look, { Element }, {})
	look(element)
	return table.concat(out, " ")
end
--: is_function(plain, { Element }, { String })

local function text_for(element)
	--: is(element, Element)
	local said = element.attributes.alttext
	if said and said:find("%S") then return said end
	for _, one in ipairs(trees.all(element, "annotation")) do
		local encoding = one.attributes.encoding or ""
		if encoding:lower():find("tex", 1, true) then return trees.words(one):match("^%s*(.-)%s*$") or "" end
	end
	return plain(element)
end
--: is_function(text_for, { Element }, { String })

function M.laid(element, options)
	--: is(element, Element); is(options, Options)
	local regular = options.fonts(400, false)
	local face = regular.primary
	local work = { options = options, face = face, metrics = font.of(face), units = face.units, by_face = { ["400"] = regular }, cores = {}, sizes = {}, deep = 0 }
	--: is(work, Work)
	local is_display = options.is_display
	if is_display == nil then is_display = mathml.value(element, "display") == "block" end
	local box = lay(work, element, { size = options.size, depth = 0, is_display = is_display, is_cramped = false, is_hidden = false, color = nil }, nil)
	local places, all = {}, {}
	--: is(places, List(Placed)); is(all, List(Drawn))
	local function look(one, x, y)
		--: is(one, Box); is(x, Number); is(y, Number)
		local own = one.element
		if own then places[#places + 1] = { element = own, x = x, y = y, w = one.w, ascent = one.ascent, descent = one.descent } end
		if one.color then all[#all + 1] = { piece = { is = "bar", x = 0, y = -one.ascent, w = one.w, h = one.ascent + one.descent, color = one.color }, x = x, y = y } end
		for _, seen in ipairs(one.pieces) do all[#all + 1] = { piece = seen, x = x, y = y } end
		for _, inner in ipairs(one.inner) do look(inner.box, x + inner.x, y + inner.y) end
	end
	--: is_function(look, { Box, Number, Number }, {})
	look(box, 0, 0)
	local function draw(list, x, y, color)
		--: is(list, DisplayList); is(x, Number); is(y, Number); is(color, Number)
		for _, one in ipairs(all) do
			local seen, left, base = one.piece, x + one.x, y + one.y
			local own = seen.color or color
			if seen.is == "word" then list:text(seen.layout, left + seen.x, base + seen.y, own)
			elseif seen.is == "bar" then list:fill(left + seen.x, base + seen.y, seen.w, seen.h, own)
			elseif seen.is == "glyphs" then
				local path = {}
				--: is(path, List(Contour))
				for _, glyph in ipairs(seen.list) do add_glyph(path, seen.face, glyph.gid, left + seen.x + glyph.x, base + seen.y + glyph.y, glyph.across, glyph.down) end
				if #path > 0 then list:shape({ path = path }, own) end
			else
				local points = {}
				--: is(points, List(Number))
				for i, v in ipairs(seen.points) do points[i] = v + (i % 2 == 1 and left or base) end
				list:stroke(points, seen.t, own)
			end
		end
	end
	return { w = box.w, ascent = box.ascent, descent = box.descent, draw = draw, text = text_for(element), places = places }
end
--: is_function(M.laid, { Element, Options }, { Laid })

return M
