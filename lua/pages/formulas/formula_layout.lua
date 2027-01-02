-- Lays out and draws a MathML element by MathML Core (https://w3c.github.io/mathml-core/). Where that leaves something open or browsers
-- differ from it, this does what Chromium does (third_party/blink/renderer/core/layout/mathml).
local display_lists = require("draw.display_list")
local math_fonts = require("pages.formulas.font")
local fonts = require("text.fonts")
local harfbuzz = require("text.harfbuzz")
local text_layout = require("text.layout")
local mathematical_alphanumerics = require("pages.formulas.mathematical_alphanumerics")
local mathml = require("pages.formulas.mathml")
local operators = require("pages.formulas.operators")
local shapes = require("draw.shape")
local dom_tree = require("pages.dom_tree")
local utf8 = require("unicode.utf8")

--: local DisplayList = display_lists.DisplayList
--: local Element = dom_tree.Element
--: local Face = fonts.Face
--: local LayoutFonts = text_layout.LayoutFonts
--: local MathFont = math_fonts.MathFont
--: local Contour = harfbuzz.GlyphContour
--: extends(text_layout.TextLayout, display_lists.RecordableTextLayout)

local M = {}

local max, min, huge = math.max, math.min, math.huge

-- get_fonts: gets a font weight and whether the fonts have to be italic. The primary font for 400 and false provides the metrics for
-- formulas.
-- font_size_px: that of the text around the formula. is_display: whether the formula has a line of its own. Without it, <math display> says
-- so.
--: Options = { get_fonts = Function({ Number, Boolean }, { LayoutFonts }), font_size_px = Number, is_display = Optional(Boolean) }
--: is_data_type(Options)
-- x, y: the start of the box's baseline, relative to the start of the formula's baseline.
--: ElementBox = { element = Element, x = Number, y = Number, width = Number, ascent = Number, descent = Number }
-- In logical pixels. draw: gets the x and y of the start of the baseline, and the color.
-- text: for screen readers. element_boxes: of all elements laid out, parents before their children.
--: FormulaLayout = { width = Number, ascent = Number, descent = Number, draw = Function({ DisplayList, Number, Number, Number }, {}), text = String, element_boxes = List(ElementBox) }

-- Positions are relative to the start of the box's baseline. Items without a color have that of the formula.
--: DrawnText = { discriminator = "text", layout = text_layout.TextLayout, x = Number, y = Number, color = Optional(Number) }
--: DrawnRectangle = { discriminator = "rectangle", x = Number, y = Number, width = Number, height = Number, color = Optional(Number) }
-- scale_x, scale_y: pixels per font unit.
--: PlacedGlyph = { glyph_id = Number, x = Number, y = Number, scale_x = Number, scale_y = Number }
--: DrawnGlyphs = { discriminator = "glyphs", face = Face, glyphs = List(PlacedGlyph), x = Number, y = Number, color = Optional(Number) }
--: DrawnLines = { discriminator = "lines", points = List(Number), thickness = Number, color = Optional(Number) }
--: DrawnItem = OneOf(DrawnText, DrawnRectangle, DrawnGlyphs, DrawnLines)
-- x, y: the start of the child's baseline.
--: Box = { width = Number, ascent = Number, descent = Number, italic_correction = Number, drawn_items = List(DrawnItem), children = List(ChildBox), element = Optional(Element), background_color = Optional(Number) }
--: ChildBox = { box = Box, x = Number, y = Number }

-- Inherited properties. math_depth and is_cramped: as in CSS math-depth and math-shift: compact, which raises superscripts less.
--: Style = { font_size = Number, math_depth = Number, is_display = Boolean, is_cramped = Boolean, is_hidden = Boolean, color = Optional(Number) }

-- The size to which an operator stretches, in the block or the inline direction.
--: BlockStretchTarget = { discriminator = "block", ascent = Number, descent = Number }
--: InlineStretchTarget = { discriminator = "inline", width = Number }
--: StretchTarget = OneOf(BlockStretchTarget, InlineStretchTarget)

--: EmbellishedOperator = { element = Element, text = String, code_point = Optional(Number), is_stretchy = Boolean, is_symmetric = Boolean, is_large = Boolean, has_movable_limits = Boolean, is_horizontal = Boolean, left_space = Number, right_space = Number }
-- One glyph or an assembly of several.
--: GlyphShape = { glyphs = List(PlacedGlyph), advance = Number, ascent = Number, descent = Number, italic_correction = Number }

-- core_operators: false for elements without a core operator.
--: LayoutContext = { options = Options, face = Face, math_font = MathFont, units_per_em = Number, fonts_by_style = Map(String, LayoutFonts), core_operators = Map(Element, OneOf(EmbellishedOperator, Boolean)), operator_font_sizes = Map(Element, Number), nesting_depth = Number }

-- MathML Core, 3.2.4 and 3.3.
local IS_GROUPING_ELEMENT = { mrow = true, mstyle = true, mphantom = true, merror = true, maction = true, semantics = true, none = true, mprescripts = true, mpadded = true }
--: is(IS_GROUPING_ELEMENT, Set(String))
local HAS_SCRIPTS = { msub = true, msup = true, msubsup = true, mmultiscripts = true, munder = true, mover = true, munderover = true }
--: is(HAS_SCRIPTS, Set(String))

local function list_rendered_children(element)
	--: is(element, Element)
	--: returns(List(Element))
	local children, index = {}, 0
	--: is(children, List(Element))
	for _, node in ipairs(element.child_nodes) do
		if node.discriminator == "element" then
			index = index + 1
			if mathml.is_child_rendered(element.name, index) and node.name ~= "annotation" and node.name ~= "annotation-xml" then children[#children + 1] = node end
		else continue end
	end
	return children
end

-- Removes white space at the ends and collapses it elsewhere. No-break spaces aren't white space here.
local function get_token_text(element)
	--: is(element, Element)
	--: returns(String)
	local text = dom_tree.get_text_content(element):gsub("[ \t\r\n\f]+", " ")
	return text:match("^ ?(.-) ?$") or ""
end

-- Operators ------------------------------------------------------------------------------

local function get_operator_space(context, element, attribute_name, default_space)
	--: is(context, LayoutContext); is(element, Element); is(attribute_name, String); is(default_space, Number)
	--: returns(Number)
	local font_size = context.operator_font_sizes[element] or context.options.font_size_px
	local attribute_value, default_width = mathml.get_attribute_value(element, attribute_name), default_space / 18 * font_size
	local length = attribute_value and mathml.parse_length(attribute_value)
	return max(0, length and mathml.length_to_pixels(length, font_size, context.math_font.x_height * font_size / context.units_per_em, default_width) or default_width)
end

local function get_operator(element)
	--: is(element, Element)
	--: returns(EmbellishedOperator)
	local text, form, is_form_explicit = get_token_text(element), "infix", false
	local form_attribute = mathml.get_attribute_value(element, "form")
	if form_attribute then form, is_form_explicit = form_attribute, true
	else
		local has_preceding_sibling, has_following_sibling = false, false
		local parent = element.parent
		for i, node in ipairs(parent and parent.child_nodes or {}) do
			if node.discriminator == "element" and node ~= element then
				if i < element.child_index then has_preceding_sibling = true else has_following_sibling = true end
			else continue end
		end
		if has_following_sibling and not has_preceding_sibling then form = "prefix" elseif has_preceding_sibling and not has_following_sibling then form = "postfix" end
	end
	local dictionary_properties = operators.get_properties(text, form, is_form_explicit)
	local code_points = utf8.decode_lossy(text)
	local code_point = #code_points == 1 and code_points[1] or nil
	local function get_boolean_attribute(name, default_value)
		--: is(name, String); is(default_value, Boolean)
		--: returns(Boolean)
		local value = mathml.get_boolean_attribute(element, name)
		if value == nil then return default_value end
		return value
	end
	local operator = { element = element, text = text, code_point = code_point, is_stretchy = get_boolean_attribute("stretchy", dictionary_properties.is_stretchy), is_symmetric = get_boolean_attribute("symmetric", dictionary_properties.is_symmetric), is_large = get_boolean_attribute("largeop", dictionary_properties.is_large),
		has_movable_limits = get_boolean_attribute("movablelimits", dictionary_properties.has_movable_limits), is_horizontal = code_point ~= nil and operators.is_horizontally_stretchy(code_point), left_space = dictionary_properties.left_space, right_space = dictionary_properties.right_space }
	--: is(operator, EmbellishedOperator)
	return operator
end

local function is_space_like(element)
	--: is(element, Element)
	--: returns(Boolean)
	if element.name == "mtext" or element.name == "mspace" then return true end
	if not IS_GROUPING_ELEMENT[element.name] then return false end
	for _, child in ipairs(list_rendered_children(element)) do
		if not is_space_like(child) then return false end
	end
	return true
end

local find_core_operator

-- Returns the core operator of the only element that isn't space-like.
local function find_core_operator_in_row(context, elements)
	--: is(context, LayoutContext); is(elements, List(Element))
	--: returns(Optional(EmbellishedOperator))
	local core = nil
	--: is(core, Optional(EmbellishedOperator))
	for _, element in ipairs(elements) do
		if not is_space_like(element) then
			if core then return nil end
			core = find_core_operator(context, element)
			if not core then return nil end
		end
	end
	return core
end

-- Returns the core operator of an embellished operator (MathML Core, 3.2.4.2), or nil if the element isn't one.
function find_core_operator(context, element)
	--: is(context, LayoutContext); is(element, Element)
	--: returns(Optional(EmbellishedOperator))
	local known_operator = context.core_operators[element]
	if known_operator ~= nil then
		if type(known_operator) == "boolean" then return nil end
		return known_operator
	end
	local core = nil
	--: is(core, Optional(EmbellishedOperator))
	if element.name == "mo" then core = get_operator(element)
	elseif HAS_SCRIPTS[element.name] or element.name == "mfrac" then
		local first_child = list_rendered_children(element)[1]
		if first_child then core = find_core_operator(context, first_child) end
	elseif IS_GROUPING_ELEMENT[element.name] then core = find_core_operator_in_row(context, list_rendered_children(element)) end
	context.core_operators[element] = core or false
	return core
end

local function is_stretchy_along(context, element, is_horizontal)
	--: is(context, LayoutContext); is(element, Element); is(is_horizontal, Boolean)
	--: returns(Boolean)
	local core = find_core_operator(context, element)
	return core ~= nil and core.is_stretchy and core.is_horizontal == is_horizontal
end

-- Glyphs ------------------------------------------------------------------------------

-- Returns a constant of the font in pixels, or fallback if the font doesn't have it.
local function get_math_constant(context, style, name, fallback)
	--: is(context, LayoutContext); is(style, Style); is(name, String); is(fallback, Number)
	--: returns(Number)
	local value = context.math_font.constants[name]
	return value and value * style.font_size / context.units_per_em or fallback
end

local function get_x_height(context, style)
	--: is(context, LayoutContext); is(style, Style)
	--: returns(Number)
	return context.math_font.x_height * style.font_size / context.units_per_em
end

local function get_axis_height(context, style)
	--: is(context, LayoutContext); is(style, Style)
	--: returns(Number)
	return get_math_constant(context, style, "axis_height", get_x_height(context, style) / 2)
end

-- For fonts that don't say.
local function get_default_rule_thickness(style)
	--: is(style, Style)
	--: returns(Number)
	return 0.05 * style.font_size
end

-- Assembles a glyph of at least target_size from parts, if possible (MathML Core, 5.3).
local function assemble_glyph(context, glyph_id, px_per_unit, target_size, is_horizontal)
	--: is(context, LayoutContext); is(glyph_id, Number); is(px_per_unit, Number); is(target_size, Number); is(is_horizontal, Boolean)
	--: returns(Optional(GlyphShape))
	local assembly = context.math_font:get_glyph_assembly(glyph_id, is_horizontal)
	if not assembly then return nil end
	local glyph_parts, count = assembly.parts, #assembly.parts
	local min_overlap, max_overlap = assembly.min_connector_overlap, huge
	local non_extender_advance, extender_advance, non_extender_count, extender_count = 0, 0, 0, 0
	for i, part in ipairs(glyph_parts) do
		if part.is_extender then extender_advance, extender_count = extender_advance + part.full_advance, extender_count + 1 else non_extender_advance, non_extender_count = non_extender_advance + part.full_advance, non_extender_count + 1 end
		if part.is_extender or i > 1 then max_overlap = min(max_overlap, part.start_connector_length) end
		if part.is_extender or i < count then max_overlap = min(max_overlap, part.end_connector_length) end
	end
	local advance_per_repetition = extender_advance - min_overlap * extender_count
	if extender_count == 0 or max_overlap < min_overlap or advance_per_repetition <= 0 then return nil end
	local target_units = target_size / px_per_unit
	-- Limits the number of parts to about 1000.
	local repetition_count = min(max(0, math.ceil((target_units - non_extender_advance + min_overlap * (non_extender_count - 1)) / advance_per_repetition)), math.floor(1000 / extender_count))
	local part_count = non_extender_count + repetition_count * extender_count
	local overlap = max_overlap
	if part_count > 1 then overlap = max(min_overlap, min(max_overlap, (non_extender_advance + repetition_count * extender_advance - target_units) / (part_count - 1))) end
	local glyphs, position = {}, 0
	--: is(glyphs, List(PlacedGlyph))
	local min_ink, max_ink = huge, -huge
	for _, part in ipairs(glyph_parts) do
		local ink_box = text_layout.get_glyph_ink_box(context.face, part.glyph_id)
		if is_horizontal then min_ink, max_ink = min(min_ink, ink_box.y0), max(max_ink, ink_box.y1) else min_ink, max_ink = min(min_ink, ink_box.x0), max(max_ink, ink_box.x1) end
		for _ = 1, part.is_extender and repetition_count or 1 do
			if is_horizontal then glyphs[#glyphs + 1] = { glyph_id = part.glyph_id, x = (position - ink_box.x0) * px_per_unit, y = 0, scale_x = px_per_unit, scale_y = px_per_unit }
			else glyphs[#glyphs + 1] = { glyph_id = part.glyph_id, x = 0, y = -(position - ink_box.y0) * px_per_unit, scale_x = px_per_unit, scale_y = px_per_unit } end
			position = position + part.full_advance - overlap
		end
	end
	if #glyphs == 0 or min_ink > max_ink then return nil end
	local size = (position + overlap) * px_per_unit
	local shape = { glyphs = glyphs, advance = size, ascent = max_ink * px_per_unit, descent = -min_ink * px_per_unit, italic_correction = assembly.italic_correction * px_per_unit }
	--: is(shape, GlyphShape)
	if not is_horizontal then
		for _, glyph in ipairs(glyphs) do glyph.x = -min_ink * px_per_unit end
		shape.advance, shape.ascent, shape.descent = (max_ink - min_ink) * px_per_unit, size, 0
	end
	return shape
end

-- Returns a glyph of at least target_size, or the largest available one. Like browsers, this ignores differences up to 1/64 pixel.
local function stretch_glyph(context, glyph_id, font_size, target_size, is_horizontal)
	--: is(context, LayoutContext); is(glyph_id, Number); is(font_size, Number); is(target_size, Number); is(is_horizontal, Boolean)
	--: returns(GlyphShape)
	local px_per_unit, math_font, largest_variant = font_size / context.units_per_em, context.math_font, nil
	--: is(largest_variant, Optional(GlyphShape))
	for _, variant_glyph_id in ipairs(math_font:list_glyph_variants(glyph_id, is_horizontal)) do
		local ink_box = text_layout.get_glyph_ink_box(context.face, variant_glyph_id)
		if ink_box.x0 <= ink_box.x1 then
			largest_variant = { glyphs = { { glyph_id = variant_glyph_id, x = 0, y = 0, scale_x = px_per_unit, scale_y = px_per_unit } }, advance = math_font:get_advance(variant_glyph_id) * px_per_unit, ascent = ink_box.y1 * px_per_unit, descent = -ink_box.y0 * px_per_unit, italic_correction = math_font:get_italic_correction(variant_glyph_id) * px_per_unit }
			if (is_horizontal and ink_box.x1 - ink_box.x0 or ink_box.y1 - ink_box.y0) * px_per_unit >= target_size - 1 / 64 then return largest_variant end
		end
	end
	local assembled_shape = assemble_glyph(context, glyph_id, px_per_unit, target_size, is_horizontal)
	if assembled_shape then return assembled_shape end
	local only_glyph = largest_variant and largest_variant.glyphs[1]
	if not largest_variant or not only_glyph then return { glyphs = {}, advance = 0, ascent = 0, descent = 0, italic_correction = 0 } end
	if not math_font.has_math_table then
		-- The font has no larger glyphs, so this scales the glyph in one direction.
		if is_horizontal then
			local ink_box = text_layout.get_glyph_ink_box(context.face, glyph_id)
			local scale = target_size / ((ink_box.x1 - ink_box.x0) * px_per_unit)
			only_glyph.scale_x, only_glyph.x = px_per_unit * scale, -ink_box.x0 * px_per_unit * scale
			largest_variant.advance = target_size
		else
			local scale = target_size / (largest_variant.ascent + largest_variant.descent)
			only_glyph.scale_y, largest_variant.ascent, largest_variant.descent = px_per_unit * scale, largest_variant.ascent * scale, largest_variant.descent * scale
		end
	end
	return largest_variant
end

-- The width of an operator that stretches vertically is that of its widest variant or part, whatever its size (MathML Core, 5.3).
local function measure_stretchy_width(context, glyph_id, font_size)
	--: is(context, LayoutContext); is(glyph_id, Number); is(font_size, Number)
	--: returns(Number)
	local math_font = context.math_font
	local width, assembly = 0, math_font:get_glyph_assembly(glyph_id, false)
	for _, variant_glyph_id in ipairs(math_font:list_glyph_variants(glyph_id, false)) do width = max(width, math_font:get_advance(variant_glyph_id)) end
	if assembly then
		for _, part in ipairs(assembly.parts) do width = max(width, math_font:get_advance(part.glyph_id)) end
	end
	return width * font_size / context.units_per_em
end

-- Boxes ------------------------------------------------------------------------------

local function create_box(width, ascent, descent)
	--: is(width, Number); is(ascent, Number); is(descent, Number)
	--: returns(Box)
	return { width = width, ascent = ascent, descent = descent, italic_correction = 0, drawn_items = {}, children = {}, element = nil, background_color = nil }
end

local function add_child(box, child, x, y)
	--: is(box, Box); is(child, Box); is(x, Number); is(y, Number)
	--: returns()
	box.children[#box.children + 1] = { box = child, x = x, y = y }
end
local function add_drawn_item(box, style, drawn_item)
	--: is(box, Box); is(style, Style); is(drawn_item, DrawnItem)
	--: returns()
	if style.is_hidden then return end
	drawn_item.color = drawn_item.color or style.color
	box.drawn_items[#box.drawn_items + 1] = drawn_item
end

-- Styles ------------------------------------------------------------------------------

-- Returns the font size at a math-depth relative to that at 0 (CSS Fonts 4, "math-depth").
local function get_math_depth_scale(context, math_depth)
	--: is(context, LayoutContext); is(math_depth, Number)
	--: returns(Number)
	local constants = context.math_font.constants
	local script_percent, script_script_percent = constants.script_percent or 0, constants.script_script_percent or 0
	if math_depth <= 0 then return 0.71 ^ math_depth end
	if math_depth == 1 then return script_percent > 0 and script_percent / 100 or 0.71 end
	return (script_script_percent > 0 and script_script_percent / 100 or 0.5041) * 0.71 ^ (math_depth - 2)
end

local function derive_script_style(context, style, depth_increase, keeps_font_size)
	--: is(context, LayoutContext); is(style, Style); is(depth_increase, Number); is(keeps_font_size, Boolean)
	--: returns(Style)
	local font_size = keeps_font_size and style.font_size or style.font_size * get_math_depth_scale(context, style.math_depth + depth_increase) / get_math_depth_scale(context, style.math_depth)
	local script_style = { font_size = font_size, math_depth = style.math_depth + depth_increase, is_display = false, is_cramped = style.is_cramped, is_hidden = style.is_hidden, color = style.color }
	--: is(script_style, Style)
	return script_style
end

local function copy_style(style)
	--: is(style, Style)
	--: returns(Style)
	return { font_size = style.font_size, math_depth = style.math_depth, is_display = style.is_display, is_cramped = style.is_cramped, is_hidden = style.is_hidden, color = style.color }
end

-- Returns the style of a child without its own attributes, by the user agent style sheet (MathML Core, appendix A).
local function get_child_style(context, parent, style, child_index)
	--: is(context, LayoutContext); is(parent, Element); is(style, Style); is(child_index, Number)
	--: returns(Style)
	local name = parent.name
	if name == "mfrac" then
		local child_style = derive_script_style(context, style, style.is_display and 0 or 1, false)
		if child_index == 2 then child_style.is_cramped = true end
		return child_style
	elseif name == "mroot" then return child_index > 1 and derive_script_style(context, style, 2, false) or style
	elseif not HAS_SCRIPTS[name] then return style end
	local has_accent, has_accent_under = false, false
	if name == "mover" or name == "munderover" then has_accent = mathml.get_boolean_attribute(parent, "accent") or false end
	if name == "munder" or name == "munderover" then has_accent_under = mathml.get_boolean_attribute(parent, "accentunder") or false end
	if child_index == 1 then
		if not has_accent then return style end
		local child_style = copy_style(style)
		child_style.is_cramped = true
		return child_style
	end
	local child_style = derive_script_style(context, style, 1, has_accent and (name == "mover" or child_index == 3) or has_accent_under and child_index == 2)
	if (name == "msub" or name == "msubsup") and child_index == 2 then child_style.is_cramped = true
	elseif name == "mmultiscripts" then
		local prescripts_index = 0
		for _, child in ipairs(list_rendered_children(parent)) do
			prescripts_index = prescripts_index + 1
			if prescripts_index >= child_index or child.name == "mprescripts" then break end
		end
		if child_index % 2 == (prescripts_index < child_index and 1 or 0) then child_style.is_cramped = true end
	end
	return child_style
end

-- Applies the element's name and attributes to the style that it inherits.
local function get_element_style(context, element, inherited_style)
	--: is(context, LayoutContext); is(element, Element); is(inherited_style, Style)
	--: returns(Style)
	local style, name = inherited_style, element.name
	local display_style, script_level, math_size, math_color = mathml.get_boolean_attribute(element, "displaystyle"), mathml.get_attribute_value(element, "scriptlevel"), mathml.get_attribute_value(element, "mathsize"), mathml.get_attribute_value(element, "mathcolor")
	if display_style == nil and not script_level and not math_size and not math_color and name ~= "mtable" and name ~= "mphantom" and name ~= "msqrt" and name ~= "mroot" then return style end
	style = copy_style(style)
	if name == "mtable" then style.is_display = false end
	if name == "mphantom" then style.is_hidden = true end
	if name == "msqrt" or name == "mroot" then style.is_cramped = true end
	if display_style ~= nil then style.is_display = display_style end
	local script_level_number = script_level and tonumber(script_level)
	if script_level and script_level_number then
		local math_depth = script_level:find("^[+-]") and style.math_depth + script_level_number or script_level_number
		style.font_size, style.math_depth = style.font_size * get_math_depth_scale(context, math_depth) / get_math_depth_scale(context, style.math_depth), math_depth
	end
	local length = math_size and mathml.parse_length(math_size)
	if length then style.font_size = max(0, mathml.length_to_pixels(length, inherited_style.font_size, get_x_height(context, inherited_style), inherited_style.font_size)) end
	if math_color == "transparent" then style.is_hidden = true elseif math_color then style.color = mathml.parse_color(math_color) end
	return style
end

-- Layout ------------------------------------------------------------------------------

local layout_element

local function get_length_attribute(context, style, element, attribute_name, percentage_basis)
	--: is(context, LayoutContext); is(style, Style); is(element, Element); is(attribute_name, String); is(percentage_basis, Number)
	--: returns(Optional(Number))
	local attribute_value = mathml.get_attribute_value(element, attribute_name)
	local length = attribute_value and mathml.parse_length(attribute_value)
	return length and mathml.length_to_pixels(length, style.font_size, get_x_height(context, style), percentage_basis)
end

-- MathML Core, 3.3.1.2. stretch_target: for the operators in the row. Without it, they stretch to the height of the other elements.
local function layout_row(context, elements, get_style, stretch_target, is_math_element)
	--: is(context, LayoutContext); is(elements, List(Element)); is(get_style, Function({ Number }, { Style })); is(stretch_target, Optional(StretchTarget)); is(is_math_element, Boolean)
	--: returns(Box)
	local has_operator_spacing = is_math_element or not find_core_operator_in_row(context, elements)
	local boxes_by_index = {}
	--: is(boxes_by_index, Map(Number, Box))
	local used_target = stretch_target
	--: is(used_target, Optional(StretchTarget))
	if not stretch_target then
		local ascent, descent, has_unstretched = 0, 0, false
		for i, element in ipairs(elements) do
			if not is_stretchy_along(context, element, false) then
				local box = layout_element(context, element, get_style(i), nil)
				boxes_by_index[i] = box
				ascent, descent, has_unstretched = max(ascent, box.ascent), max(descent, box.descent), true
			end
		end
		if not has_unstretched then
			for i, element in ipairs(elements) do
				local box = layout_element(context, element, get_style(i), { discriminator = "block", ascent = 0, descent = 0 })
				ascent, descent = max(ascent, box.ascent), max(descent, box.descent)
			end
		end
		used_target = { discriminator = "block", ascent = ascent, descent = descent }
	end
	local row, x = create_box(0, 0, 0), 0
	for i, element in ipairs(elements) do
		local box = boxes_by_index[i]
		if not box then
			local is_stretched = used_target and is_stretchy_along(context, element, used_target.discriminator == "inline")
			box = layout_element(context, element, get_style(i), is_stretched and used_target or nil)
		end
		local core_operator = has_operator_spacing and find_core_operator(context, element)
		if core_operator then x = x + get_operator_space(context, core_operator.element, "lspace", core_operator.left_space) end
		add_child(row, box, x, 0)
		x = x + box.width
		if core_operator then x = x + get_operator_space(context, core_operator.element, "rspace", core_operator.right_space) end
		row.ascent, row.descent = max(row.ascent, box.ascent), max(row.descent, box.descent)
	end
	row.width = max(0, x)
	return row
end

-- Lays out the children of an element like those of an <mrow>.
local function layout_children(context, element, style, stretch_target)
	--: is(context, LayoutContext); is(element, Element); is(style, Style); is(stretch_target, Optional(StretchTarget))
	--: returns(Box)
	return layout_row(context, list_rendered_children(element), function(index) return get_child_style(context, element, style, index) end, stretch_target, element.name == "math")
end

local WEIGHTS = { bold = 700, normal = 400 }
--: is(WEIGHTS, Map(String, Number))

local function get_fonts(context, weight, is_italic)
	--: is(context, LayoutContext); is(weight, Number); is(is_italic, Boolean)
	--: returns(LayoutFonts)
	local key = weight .. (is_italic and "i" or "")
	local known_fonts = context.fonts_by_style[key]
	if not known_fonts then
		known_fonts = context.options.get_fonts(weight, is_italic)
		context.fonts_by_style[key] = known_fonts
	end
	return known_fonts
end

-- Returns whether none of the fonts has some character.
local function has_missing_glyph(text_run)
	--: is(text_run, text_layout.TextLayout)
	--: returns(Boolean)
	for _, line in ipairs(text_run.lines) do
		for _, run in ipairs(line.glyph_runs) do
			for _, glyph in ipairs(run.glyphs) do
				if glyph.glyph_id == 0 then return true end
			end
		end
	end
	return false
end

-- MathML Core, 3.2.1.1.
local function layout_token(context, element, style)
	--: is(context, LayoutContext); is(element, Element); is(style, Style)
	--: returns(Box)
	local text, box = get_token_text(element), create_box(0, 0, 0)
	if text == "" then return box end
	local css_declarations = mathml.get_css_declarations(element)
	local weight, is_italic = css_declarations["font-weight"] and (WEIGHTS[css_declarations["font-weight"]] or tonumber(css_declarations["font-weight"])) or 400, css_declarations["font-style"] == "italic"
	local variant, code_points = mathml.get_attribute_value(element, "mathvariant"), utf8.decode_lossy(text)
	if not variant and element.name == "mi" and #code_points == 1 then variant = "italic" end
	local characters, is_glyph_missing, character_style = {}, false, variant
	--: is(characters, List(String))
	for i, code_point in ipairs(code_points) do
		local styled_code_point = variant and mathematical_alphanumerics.get_styled_code_point(code_point, variant) or code_point
		local _, detected_style = mathematical_alphanumerics.get_plain_letter(styled_code_point)
		if detected_style and not context.face.harfbuzz_font:find_glyph(styled_code_point) then is_glyph_missing, character_style = true, detected_style end
		characters[i] = utf8.encode_code_point(styled_code_point)
	end
	local function remove_mathematical_style()
		--: returns()
		for i, code_point in ipairs(code_points) do
			local plain_code_point = mathematical_alphanumerics.get_plain_letter(code_point)
			characters[i] = utf8.encode_code_point(plain_code_point)
		end
	end
	-- If the font doesn't have the mathematical alphanumeric symbols, use bold and italic fonts.
	local is_font_style = character_style == "bold" or character_style == "italic" or character_style == "bold-italic"
	if is_glyph_missing and is_font_style then
		remove_mathematical_style()
		if character_style ~= "italic" then weight = max(weight, 700) end
		if character_style ~= "bold" then is_italic = true end
	end
	local text_run = text_layout.create_layout(table.concat(characters), { fonts = get_fonts(context, weight, is_italic), size = style.font_size, direction = nil, language = nil })
	-- For other styles, another font may have the symbols. If none has them, show plain letters.
	if is_glyph_missing and not is_font_style and has_missing_glyph(text_run) then
		remove_mathematical_style()
		text_run = text_layout.create_layout(table.concat(characters), { fonts = get_fonts(context, weight, is_italic), size = style.font_size, direction = nil, language = nil })
	end
	local line_box = text_run.lines[1]
	if not line_box then return box end
	local ascent, descent = -huge, -huge
	for _, run in ipairs(line_box.glyph_runs) do
		local px_per_unit = style.font_size / run.face.units_per_em
		for _, glyph in ipairs(run.glyphs) do
			local ink_box, drawing_offset = text_layout.get_glyph_ink_box(run.face, glyph.glyph_id), glyph.drawing_offset
			if ink_box.x0 <= ink_box.x1 then
				local offset_y = drawing_offset and drawing_offset.y or 0
				ascent, descent = max(ascent, ink_box.y1 * px_per_unit - offset_y), max(descent, -ink_box.y0 * px_per_unit + offset_y)
			end
		end
	end
	box.width = text_run:get_max_content_width()
	if ascent > -huge then box.ascent, box.descent = ascent, descent end
	add_drawn_item(box, style, { discriminator = "text", layout = text_run, x = 0, y = -line_box.baseline })
	return box
end

-- MathML Core, 3.2.4.3.
local function layout_operator(context, element, style, stretch_target)
	--: is(context, LayoutContext); is(element, Element); is(style, Style); is(stretch_target, Optional(StretchTarget))
	--: returns(Box)
	context.operator_font_sizes[element] = style.font_size
	local core_operator = find_core_operator(context, element)
	local glyph_id = core_operator and core_operator.code_point and context.face.harfbuzz_font:find_glyph(core_operator.code_point)
	if not core_operator or not glyph_id or not (core_operator.is_stretchy or core_operator.is_large and style.is_display) then return layout_token(context, element, style) end
	local axis_height = get_axis_height(context, style)
	local target_size, target_ascent, target_descent, target_width, block_target = 0, 0, 0, 0, nil
	--: is(block_target, Optional(BlockStretchTarget))
	if stretch_target then
		if stretch_target.discriminator == "inline" then target_width = stretch_target.width else block_target = stretch_target end
	end
	if not core_operator.is_stretchy then target_size = get_math_constant(context, style, "display_operator_min_height", 1.4 * style.font_size)
	elseif core_operator.is_horizontal then
		target_size = target_width
	elseif block_target then
		target_ascent, target_descent = block_target.ascent, block_target.descent
		if core_operator.is_symmetric then
			local half_size = max(target_ascent - axis_height, target_descent + axis_height)
			target_ascent, target_descent = half_size + axis_height, half_size - axis_height
		end
		local ink_box = text_layout.get_glyph_ink_box(context.face, glyph_id)
		local unstretched_size = ink_box.x0 <= ink_box.x1 and (ink_box.y1 - ink_box.y0) * style.font_size / context.units_per_em or 0
		local min_size = max(0, get_length_attribute(context, style, element, "minsize", unstretched_size) or unstretched_size)
		local max_size = max(min_size, get_length_attribute(context, style, element, "maxsize", unstretched_size) or huge)
		target_size = target_ascent + target_descent
		local clamped_size = target_size
		if target_size <= 0 then
			target_ascent, clamped_size = min_size / 2 + axis_height, min_size
		elseif target_size < min_size or target_size > max_size then
			clamped_size = target_size < min_size and min_size or max_size
			target_ascent = max(0, target_ascent - axis_height) * clamped_size / target_size + axis_height
		end
		if clamped_size ~= target_size then target_descent = clamped_size - target_ascent end
		target_size = clamped_size
	end
	local shape = stretch_glyph(context, glyph_id, style.font_size, target_size, core_operator.is_horizontal)
	local first_glyph = shape.glyphs[1]
	if first_glyph and not context.math_font.has_math_table and not core_operator.is_stretchy then
		-- Scales the glyph in both directions.
		local horizontal_scale = first_glyph.scale_y / first_glyph.scale_x
		first_glyph.scale_x, shape.advance = first_glyph.scale_y, shape.advance * horizontal_scale
	end
	local shift_down = 0
	if core_operator.is_stretchy and not core_operator.is_horizontal then shift_down = (shape.ascent - shape.descent - (target_ascent - target_descent)) / 2
	elseif core_operator.is_large and core_operator.is_symmetric then shift_down = (shape.ascent - shape.descent) / 2 - axis_height end
	local width = shape.advance
	if core_operator.is_stretchy then width = core_operator.is_horizontal and context.math_font:get_advance(glyph_id) * style.font_size / context.units_per_em or measure_stretchy_width(context, glyph_id, style.font_size) end
	local box = create_box(width, shape.ascent - shift_down, shape.descent + shift_down)
	box.italic_correction = shape.italic_correction
	add_drawn_item(box, style, { discriminator = "glyphs", face = context.face, glyphs = shape.glyphs, x = (width - shape.advance) / 2, y = shift_down })
	return box
end

-- MathML Core, 3.3.2.
local function layout_fraction(context, element, style)
	--: is(context, LayoutContext); is(element, Element); is(style, Style)
	--: returns(Optional(Box))
	local children = list_rendered_children(element)
	local numerator, denominator = children[1], children[2]
	if not numerator or not denominator or #children > 2 then return nil end
	local numerator_box, denominator_box = layout_element(context, numerator, get_child_style(context, element, style, 1), nil), layout_element(context, denominator, get_child_style(context, element, style, 2), nil)
	local default_thickness = get_math_constant(context, style, "fraction_rule_thickness", get_default_rule_thickness(style))
	local rule_thickness, axis_height, is_display = max(0, get_length_attribute(context, style, element, "linethickness", default_thickness) or default_thickness), get_axis_height(context, style), style.is_display
	local numerator_shift, denominator_shift
	if rule_thickness > 0 then
		local numerator_gap_min = get_math_constant(context, style, is_display and "fraction_numerator_display_gap_min" or "fraction_numerator_gap_min", (is_display and 3 or 1) * get_default_rule_thickness(style))
		local denominator_gap_min = get_math_constant(context, style, is_display and "fraction_denominator_display_gap_min" or "fraction_denominator_gap_min", numerator_gap_min)
		numerator_shift = max(get_math_constant(context, style, is_display and "fraction_numerator_display_shift_up" or "fraction_numerator_shift_up", 0), axis_height + rule_thickness / 2 + numerator_gap_min + numerator_box.descent)
		denominator_shift = max(get_math_constant(context, style, is_display and "fraction_denominator_display_shift_down" or "fraction_denominator_shift_down", 0), rule_thickness / 2 + denominator_gap_min + denominator_box.ascent - axis_height)
	else
		numerator_shift, denominator_shift = get_math_constant(context, style, is_display and "stack_top_display_shift_up" or "stack_top_shift_up", 0), get_math_constant(context, style, is_display and "stack_bottom_display_shift_down" or "stack_bottom_shift_down", 0)
		local missing_gap = get_math_constant(context, style, is_display and "stack_display_gap_min" or "stack_gap_min", (is_display and 7 or 3) * get_default_rule_thickness(style)) - (denominator_shift - denominator_box.ascent + numerator_shift - numerator_box.descent)
		if missing_gap > 0 then numerator_shift, denominator_shift = numerator_shift + missing_gap / 2, denominator_shift + missing_gap / 2 end
	end
	-- Like browsers, this adds a pixel at each side, so that the bars of adjacent fractions don't touch.
	local content_width = max(numerator_box.width, denominator_box.width)
	local box = create_box(content_width + 2, max(0, numerator_shift + numerator_box.ascent, denominator_box.ascent - denominator_shift), max(0, numerator_box.descent - numerator_shift, denominator_shift + denominator_box.descent))
	add_child(box, numerator_box, 1 + (content_width - numerator_box.width) / 2, -numerator_shift)
	add_child(box, denominator_box, 1 + (content_width - denominator_box.width) / 2, denominator_shift)
	if rule_thickness > 0 then add_drawn_item(box, style, { discriminator = "rectangle", x = 1, y = -axis_height - rule_thickness / 2, width = content_width, height = rule_thickness }) end
	return box
end

-- MathML Core, 3.3.3.
local function layout_radical(context, element, style)
	--: is(context, LayoutContext); is(element, Element); is(style, Style)
	--: returns(Optional(Box))
	local base, degree = nil, nil
	--: is(base, Optional(Box)); is(degree, Optional(Box))
	if element.name == "msqrt" then base = layout_children(context, element, style, nil)
	else
		local children = list_rendered_children(element)
		local base_element, degree_element = children[1], children[2]
		if not base_element or not degree_element or #children > 2 then return nil end
		base, degree = layout_element(context, base_element, get_child_style(context, element, style, 1), nil), layout_element(context, degree_element, get_child_style(context, element, style, 2), nil)
	end
	local default_thickness = get_default_rule_thickness(style)
	local rule_thickness = get_math_constant(context, style, "radical_rule_thickness", default_thickness)
	local vertical_gap = get_math_constant(context, style, style.is_display and "radical_display_vertical_gap" or "radical_vertical_gap", style.is_display and default_thickness + get_x_height(context, style) / 4 or 5 * default_thickness / 4)
	local extra_ascender = get_math_constant(context, style, "radical_extra_ascender", rule_thickness)
	local kern_before_degree, kern_after_degree = 0, 0
	if degree then
		kern_before_degree = max(0, get_math_constant(context, style, "radical_kern_before_degree", 5 / 18 * style.font_size))
		kern_after_degree = max(-degree.width, get_math_constant(context, style, "radical_kern_after_degree", -10 / 18 * style.font_size))
	end
	local target_size = base.ascent + base.descent + vertical_gap + rule_thickness
	local glyph_id = context.math_font.has_math_table and context.face.harfbuzz_font:find_glyph(0x221A)
	-- Without a font for formulas, the sign consists of lines.
	local radical_sign = glyph_id and stretch_glyph(context, glyph_id, style.font_size, target_size, false) or { glyphs = {}, advance = 0.6 * style.font_size, ascent = target_size, descent = 0, italic_correction = 0 }
	--: is(radical_sign, GlyphShape)
	local sign_height = radical_sign.ascent + radical_sign.descent
	local ascent = base.ascent + vertical_gap + rule_thickness + extra_ascender
	local descent = max(base.descent, sign_height + extra_ascender - ascent)
	local degree_raise = (context.math_font.constants.radical_degree_bottom_raise_percent or 60) / 100 * sign_height
	if degree then
		ascent = max(ascent, -descent + degree_raise + degree.descent + degree.ascent)
		descent = max(descent, descent - degree_raise + degree.descent + degree.ascent)
	end
	local sign_x = (degree and degree.width or 0) + kern_before_degree + kern_after_degree
	local box = create_box(sign_x + (glyph_id and measure_stretchy_width(context, glyph_id, style.font_size) or radical_sign.advance) + base.width, ascent, descent)
	add_child(box, base, sign_x + radical_sign.advance, 0)
	if degree then add_child(box, degree, kern_before_degree, descent - degree_raise - degree.descent) end
	local rule_y = -(base.ascent + vertical_gap + rule_thickness)
	if glyph_id then add_drawn_item(box, style, { discriminator = "glyphs", face = context.face, glyphs = radical_sign.glyphs, x = sign_x, y = rule_y + radical_sign.ascent })
	else
		local font_size, sign_bottom = style.font_size, rule_y + sign_height
		local half_thickness = rule_thickness / 2
		add_drawn_item(box, style, { discriminator = "lines", points = { sign_x + 0.05 * font_size, sign_bottom - 0.32 * font_size, sign_x + 0.17 * font_size, sign_bottom - 0.4 * font_size, sign_x + 0.32 * font_size, sign_bottom - half_thickness, sign_x + 0.6 * font_size, rule_y + half_thickness }, thickness = rule_thickness })
	end
	add_drawn_item(box, style, { discriminator = "rectangle", x = sign_x + radical_sign.advance, y = rule_y, width = base.width, height = rule_thickness })
	return box
end

--: ScriptPair = { subscript = Optional(Box), superscript = Optional(Box) }

-- MathML Core, 3.4.1.
local function layout_scripts(context, style, base, postscripts, prescripts)
	--: is(context, LayoutContext); is(style, Style); is(base, Box); is(postscripts, List(ScriptPair)); is(prescripts, List(ScriptPair))
	--: returns(Box)
	local x_height_px, font_size = get_x_height(context, style), style.font_size
	local subscript_top_max, superscript_bottom_min, script_gap_min = get_math_constant(context, style, "subscript_top_max", 4 * x_height_px / 5), get_math_constant(context, style, "superscript_bottom_min", x_height_px / 4), get_math_constant(context, style, "sub_superscript_gap_min", font_size / 5)
	local superscript_bottom_max = get_math_constant(context, style, "superscript_bottom_max_with_subscript", 4 * x_height_px / 5)
	local min_shift_down = max(get_math_constant(context, style, "subscript_shift_down", x_height_px / 3), base.descent + get_math_constant(context, style, "subscript_baseline_drop_min", x_height_px / 2))
	local min_shift_up = max(get_math_constant(context, style, style.is_cramped and "superscript_shift_up_cramped" or "superscript_shift_up", x_height_px), base.ascent - get_math_constant(context, style, "superscript_baseline_drop_max", x_height_px / 2))
	local subscript_shift, superscript_shift = 0, 0
	-- A single script can be entirely above its own baseline, such as a minus sign, so its descent can be negative.
	local first_pair = postscripts[1]
	local initial_extent = first_pair and not (first_pair.subscript and first_pair.superscript) and -huge or 0
	local ascent, descent, space_after_script = initial_extent, initial_extent, get_math_constant(context, style, "space_after_script", font_size / 5)
	for _, script_pairs in ipairs({ postscripts, prescripts }) do
		for _, pair in ipairs(script_pairs) do
			local subscript, superscript, shift_down, shift_up = pair.subscript, pair.superscript, 0, 0
			if subscript then shift_down, descent = max(min_shift_down, subscript.ascent - subscript_top_max), max(descent, subscript.descent) end
			if superscript then shift_up, ascent = max(min_shift_up, superscript_bottom_min + superscript.descent), max(ascent, superscript.ascent) end
			if subscript and superscript then
				local gap = shift_down - subscript.ascent + shift_up - superscript.descent
				if gap < script_gap_min then
					local extra_shift = min(superscript_bottom_max - (shift_up - superscript.descent), script_gap_min - gap)
					if extra_shift > 0 then shift_up, gap = shift_up + extra_shift, gap + extra_shift end
					if gap < script_gap_min then shift_down = shift_down + script_gap_min - gap end
				end
			end
			subscript_shift, superscript_shift = max(subscript_shift, shift_down), max(superscript_shift, shift_up)
		end
	end
	local box, x = create_box(0, max(0, base.ascent, ascent + superscript_shift), max(0, base.descent, descent + subscript_shift)), 0
	for _, pair in ipairs(prescripts) do
		local subscript, superscript = pair.subscript, pair.superscript
		x = x + space_after_script + max(subscript and subscript.width or 0, superscript and superscript.width or 0)
		if subscript then add_child(box, subscript, x - subscript.width, subscript_shift) end
		if superscript then add_child(box, superscript, x - superscript.width, -superscript_shift) end
	end
	add_child(box, base, x, 0)
	x = x + base.width
	local italic_correction = min(base.width, base.italic_correction)
	for _, pair in ipairs(postscripts) do
		local subscript, superscript = pair.subscript, pair.superscript
		if subscript then add_child(box, subscript, max(0, x - italic_correction), subscript_shift) end
		if superscript then add_child(box, superscript, x, -superscript_shift) end
		x = x + space_after_script + max(subscript and subscript.width or 0, superscript and superscript.width or 0)
	end
	box.width = x
	return box
end

-- MathML Core, 3.4.2.
local function layout_under_over(context, element, style, stretch_target)
	--: is(context, LayoutContext); is(element, Element); is(style, Style); is(stretch_target, Optional(StretchTarget))
	--: returns(Optional(Box))
	local children, name = list_rendered_children(element), element.name
	local base_element = children[1]
	if not base_element or #children ~= (name == "munderover" and 3 or 2) then return nil end
	local core_operator = find_core_operator(context, base_element)
	-- The base, the underscript and the overscript stretch to the width of the widest one.
	local max_width, has_unstretched, boxes_by_index = 0, false, {}
	--: is(boxes_by_index, Map(Number, Box))
	for i, child in ipairs(children) do
		if not is_stretchy_along(context, child, true) then
			-- The base stretches vertically only if stretch_target says so.
			local box = layout_element(context, child, get_child_style(context, element, style, i), i == 1 and stretch_target and stretch_target.discriminator == "block" and is_stretchy_along(context, child, false) and stretch_target or nil)
			boxes_by_index[i] = box
			max_width, has_unstretched = max(max_width, box.width), true
		end
	end
	if not has_unstretched then
		for i, child in ipairs(children) do
			if i > 1 or not stretch_target then max_width = max(max_width, layout_element(context, child, get_child_style(context, element, style, i), { discriminator = "inline", width = 0 }).width) end
		end
	end
	for i, child in ipairs(children) do
		if not boxes_by_index[i] then
			local target_width = i == 1 and stretch_target and stretch_target.discriminator == "inline" and stretch_target.width or max_width
			boxes_by_index[i] = layout_element(context, child, get_child_style(context, element, style, i), { discriminator = "inline", width = target_width })
		end
	end
	local base, under, over = boxes_by_index[1], name ~= "mover" and boxes_by_index[2] or nil, name == "mover" and boxes_by_index[2] or name == "munderover" and boxes_by_index[3] or nil
	if not base then return nil end
	local default_thickness, is_large, is_horizontally_stretchy = get_default_rule_thickness(style), core_operator ~= nil and core_operator.is_large, core_operator ~= nil and core_operator.is_stretchy and core_operator.is_horizontal
	local box, width = create_box(0, base.ascent, base.descent), max(base.width, under and under.width or 0, over and over.width or 0)
	if over then
		local gap, extra_ascender = 0, 0
		if is_large or is_horizontally_stretchy then
			gap = max(over.descent + get_math_constant(context, style, is_large and "upper_limit_gap_min" or "stretch_stack_gap_above_min", 0), get_math_constant(context, style, is_large and "upper_limit_baseline_rise_min" or "stretch_stack_top_shift_up", 0))
		else
			extra_ascender = get_math_constant(context, style, "overbar_extra_ascender", default_thickness)
			if mathml.get_boolean_attribute(element, "accent") then gap = over.descent + max(0, get_math_constant(context, style, "accent_base_height", get_x_height(context, style) / 2) - base.ascent)
			else gap = over.descent + get_math_constant(context, style, "overbar_vertical_gap", 3 * default_thickness) end
		end
		add_child(box, over, (width - over.width) / 2, -(base.ascent + gap))
		box.ascent = base.ascent + gap + over.ascent + extra_ascender
	end
	add_child(box, base, (width - base.width) / 2, 0)
	if under then
		local gap, extra_descender = 0, 0
		if is_large or is_horizontally_stretchy then
			gap = max(get_math_constant(context, style, is_large and "lower_limit_gap_min" or "stretch_stack_gap_below_min", 0), get_math_constant(context, style, is_large and "lower_limit_baseline_drop_min" or "stretch_stack_bottom_shift_down", 0) - under.ascent)
		else
			extra_descender = get_math_constant(context, style, "underbar_extra_descender", default_thickness)
			if not mathml.get_boolean_attribute(element, "accentunder") then gap = get_math_constant(context, style, "underbar_vertical_gap", 3 * default_thickness) end
		end
		add_child(box, under, (width - under.width) / 2, base.descent + gap + under.ascent)
		box.descent = base.descent + gap + under.ascent + under.descent + extra_descender
	end
	box.width, box.ascent, box.descent = width, max(0, box.ascent), max(0, box.descent)
	return box
end

local function layout_scripted_element(context, element, style, stretch_target)
	--: is(context, LayoutContext); is(element, Element); is(style, Style); is(stretch_target, Optional(StretchTarget))
	--: returns(Optional(Box))
	local children, name = list_rendered_children(element), element.name
	local base_element = children[1]
	if not base_element or base_element.name == "mprescripts" then return nil end
	if name == "munder" or name == "mover" or name == "munderover" then
		local core_operator = find_core_operator(context, base_element)
		if style.is_display or not core_operator or not core_operator.has_movable_limits then return layout_under_over(context, element, style, stretch_target) end
	end
	if name ~= "mmultiscripts" and #children ~= ((name == "msubsup" or name == "munderover") and 3 or 2) then return nil end
	local postscripts, prescripts = {}, {}
	--: is(postscripts, List(ScriptPair)); is(prescripts, List(ScriptPair))
	local function layout_script(index)
		--: is(index, Number)
		--: returns(Optional(Box))
		local child = children[index]
		return child and layout_element(context, child, get_child_style(context, element, style, index), nil)
	end
	if name == "msub" or name == "munder" then postscripts[1] = { subscript = layout_script(2) }
	elseif name == "msup" or name == "mover" then postscripts[1] = { superscript = layout_script(2) }
	elseif name ~= "mmultiscripts" then postscripts[1] = { subscript = layout_script(2), superscript = layout_script(3) }
	else
		local script_pairs, i = postscripts, 2
		while i <= #children do
			local child = children[i]
			if child and child.name == "mprescripts" then
				if script_pairs == prescripts then return nil end
				script_pairs, i = prescripts, i + 1
			else
				local next_child = children[i + 1]
				if not next_child or next_child.name == "mprescripts" then return nil end
				script_pairs[#script_pairs + 1] = { subscript = layout_script(i), superscript = layout_script(i + 1) }
				i = i + 2
			end
		end
	end
	return layout_scripts(context, style, layout_element(context, base_element, get_child_style(context, element, style, 1), nil), postscripts, prescripts)
end

--: FormulaTableCell = { box = Box, horizontal_alignment = String, padding_top = Number, padding_right = Number, padding_bottom = Number, padding_left = Number, border_widths = Map(String, Number), border_colors = Map(String, Number) }

-- Returns the word at the index, or the last word if there are fewer.
local function get_word_or_last(text, index)
	--: is(text, Optional(String)); is(index, Number)
	--: returns(Optional(String))
	local word, count = nil, 0
	--: is(word, Optional(String))
	for next_word in (text or ""):gmatch("%S+") do
		count = count + 1
		if count <= index then word = next_word end
	end
	return word
end

local function layout_cell(context, element, style, inherited_alignment)
	--: is(context, LayoutContext); is(element, Element); is(style, Style); is(inherited_alignment, Optional(String))
	--: returns(FormulaTableCell)
	local cell_style, css_declarations = get_element_style(context, element, style), element.name == "mtd" and mathml.get_css_declarations(element) or {}
	--: is(css_declarations, Map(String, String))
	local font_size, x_height_px = cell_style.font_size, get_x_height(context, cell_style)
	local function get_padding(padding_side, default_padding)
		--: is(padding_side, String); is(default_padding, Number)
		--: returns(Number)
		local length = mathml.parse_length(css_declarations["padding-" .. padding_side] or "")
		return length and mathml.length_to_pixels(length, font_size, x_height_px, 0) or default_padding
	end
	local box = element.name == "mtd" and layout_children(context, element, cell_style, nil) or layout_element(context, element, style, nil)
	local cell = { box = box, horizontal_alignment = css_declarations["text-align"] or inherited_alignment or "center", padding_top = get_padding("top", x_height_px / 2), padding_right = get_padding("right", 0.4 * font_size), padding_bottom = get_padding("bottom", x_height_px / 2), padding_left = get_padding("left", 0.4 * font_size),
		border_widths = {}, border_colors = {} }
	--: is(cell, FormulaTableCell)
	for _, border_side in ipairs({ "top", "right", "bottom", "left" }) do
		local width, color = (css_declarations["border-" .. border_side] or ""):match("^(%S+)%s+solid%s*(.*)$")
		local length = width and mathml.parse_length(width)
		if length then
			-- CSS rounds border widths down to whole pixels, but to at least one.
			local border_width = mathml.length_to_pixels(length, font_size, x_height_px, 0)
			cell.border_widths[border_side] = border_width > 0 and max(1, math.floor(border_width)) or 0
			cell.border_colors[border_side] = mathml.parse_color(color or "")
		end
	end
	return cell
end

-- Lays out a table like CSS, and centers it on the math axis (MathML Core, 3.5).
local function layout_table(context, element, style)
	--: is(context, LayoutContext); is(element, Element); is(style, Style)
	--: returns(Box)
	local rows, column_widths = {}, {}
	--: is(rows, List(List(FormulaTableCell))); is(column_widths, List(Number))
	for r, row_element in ipairs(list_rendered_children(element)) do
		local cells = {}
		--: is(cells, List(FormulaTableCell))
		local is_row = row_element.name == "mtr"
		local row_style, column_alignments = get_element_style(context, row_element, style), is_row and mathml.get_attribute_value(row_element, "columnalign") or mathml.get_attribute_value(element, "columnalign")
		local cell_elements = is_row and list_rendered_children(row_element) or { row_element }
		for c, cell_element in ipairs(cell_elements) do
			local cell = layout_cell(context, cell_element, row_style, cell_element.name == "mtd" and mathml.get_attribute_value(cell_element, "columnalign") or get_word_or_last(column_alignments, c))
			cells[c] = cell
			column_widths[c] = max(column_widths[c] or 0, cell.box.width + cell.padding_left + cell.padding_right + (cell.border_widths.left or 0) + (cell.border_widths.right or 0))
		end
		rows[r] = cells
	end
	local box, y = create_box(0, 0, 0), 0
	for _, column_width in ipairs(column_widths) do box.width = box.width + column_width end
	for r, cells in ipairs(rows) do
		local ascent, descent = 0, 0
		for _, cell in ipairs(cells) do
			ascent, descent = max(ascent, cell.box.ascent + cell.padding_top + (cell.border_widths.top or 0)), max(descent, cell.box.descent + cell.padding_bottom + (cell.border_widths.bottom or 0))
		end
		local x = 0
		for c, cell in ipairs(cells) do
			local width, border_widths = column_widths[c] or 0, cell.border_widths
			local border_left, border_right = border_widths.left or 0, border_widths.right or 0
			local free_width = width - cell.box.width - cell.padding_left - cell.padding_right - border_left - border_right
			add_child(box, cell.box, x + border_left + cell.padding_left + (cell.horizontal_alignment == "left" and 0 or cell.horizontal_alignment == "right" and free_width or free_width / 2), y + ascent)
			local height = ascent + descent
			if border_left > 0 then add_drawn_item(box, style, { discriminator = "rectangle", x = x, y = y, width = border_left, height = height, color = cell.border_colors.left }) end
			if border_right > 0 then add_drawn_item(box, style, { discriminator = "rectangle", x = x + width - border_right, y = y, width = border_right, height = height, color = cell.border_colors.right }) end
			if (border_widths.top or 0) > 0 then add_drawn_item(box, style, { discriminator = "rectangle", x = x, y = y, width = width, height = border_widths.top or 0, color = cell.border_colors.top }) end
			if (border_widths.bottom or 0) > 0 then add_drawn_item(box, style, { discriminator = "rectangle", x = x, y = y + height - (border_widths.bottom or 0), width = width, height = border_widths.bottom or 0, color = cell.border_colors.bottom }) end
			x = x + width
		end
		y = y + ascent + descent
	end
	-- So far, y was relative to the top of the table.
	local table_ascent = y / 2 + get_axis_height(context, style)
	box.ascent, box.descent = table_ascent, y - table_ascent
	for _, child in ipairs(box.children) do child.y = child.y - table_ascent end
	for _, drawn_item in ipairs(box.drawn_items) do
		if drawn_item.discriminator == "rectangle" then drawn_item.y = drawn_item.y - table_ascent else continue end
	end
	return box
end

local function layout_space(context, element, style)
	--: is(context, LayoutContext); is(element, Element); is(style, Style)
	--: returns(Box)
	local ascent = max(0, get_length_attribute(context, style, element, "height", 0) or 0)
	local margin_left = mathml.parse_length(mathml.get_css_declarations(element)["margin-left"] or "")
	return create_box(max(0, get_length_attribute(context, style, element, "width", 0) or 0) + (margin_left and mathml.length_to_pixels(margin_left, style.font_size, get_x_height(context, style), 0) or 0), ascent, max(0, get_length_attribute(context, style, element, "depth", 0) or 0))
end

-- MathML Core, 3.3.6.
local function layout_padded(context, element, style)
	--: is(context, LayoutContext); is(element, Element); is(style, Style)
	--: returns(Box)
	local content = layout_children(context, element, style, nil)
	local function get_non_negative_length(name)
		--: is(name, String)
		--: returns(Optional(Number))
		local length = get_length_attribute(context, style, element, name, 0)
		return length and length >= 0 and length or nil
	end
	local box = create_box(get_non_negative_length("width") or content.width, get_non_negative_length("height") or content.ascent, get_non_negative_length("depth") or content.descent)
	add_child(box, content, get_non_negative_length("lspace") or 0, -(get_length_attribute(context, style, element, "voffset", 0) or 0))
	return box
end

-- stretch_target: pass it only if the element stretches in that direction.
function layout_element(context, element, inherited_style, stretch_target)
	--: is(context, LayoutContext); is(element, Element); is(inherited_style, Style); is(stretch_target, Optional(StretchTarget))
	--: returns(Box)
	local style, name = get_element_style(context, element, inherited_style), element.name
	if context.nesting_depth >= mathml.MAX_NESTING_DEPTH then return create_box(0, 0, 0) end
	context.nesting_depth = context.nesting_depth + 1
	local box = nil
	--: is(box, Optional(Box))
	if name == "mo" then box = layout_operator(context, element, style, stretch_target)
	elseif mathml.is_token_element(name) or not mathml.is_known_element(name) and #list_rendered_children(element) == 0 then box = layout_token(context, element, style)
	elseif name == "mspace" then box = layout_space(context, element, style)
	elseif name == "mpadded" then box = layout_padded(context, element, style)
	elseif name == "mfrac" then box = layout_fraction(context, element, style)
	elseif name == "msqrt" or name == "mroot" then box = layout_radical(context, element, style)
	elseif name == "mtable" then box = layout_table(context, element, style)
	elseif HAS_SCRIPTS[name] then box = layout_scripted_element(context, element, style, stretch_target) end
	-- Elements with a wrong number of children are laid out like <mrow>, as MathML Core says. So are unknown elements with children.
	box = box or layout_children(context, element, style, stretch_target)
	context.nesting_depth = context.nesting_depth - 1
	local background_color = mathml.get_attribute_value(element, "mathbackground")
	if name == "merror" then
		-- The user agent style sheet: border: 1px solid red; background-color: lightYellow.
		local error_box = create_box(box.width + 2, box.ascent + 1, box.descent + 1)
		add_child(error_box, box, 1, 0)
		error_box.background_color = 0xFFFFFFE0
		local red, height = 0xFFFF0000, box.ascent + box.descent
		add_drawn_item(error_box, style, { discriminator = "rectangle", x = 0, y = -error_box.ascent, width = error_box.width, height = 1, color = red })
		add_drawn_item(error_box, style, { discriminator = "rectangle", x = 0, y = box.descent, width = error_box.width, height = 1, color = red })
		add_drawn_item(error_box, style, { discriminator = "rectangle", x = 0, y = -box.ascent, width = 1, height = height, color = red })
		add_drawn_item(error_box, style, { discriminator = "rectangle", x = error_box.width - 1, y = -box.ascent, width = 1, height = height, color = red })
		box = error_box
	end
	if background_color and background_color ~= "transparent" and not style.is_hidden then box.background_color = mathml.parse_color(background_color) end
	box.element = element
	return box
end

-- Drawing ------------------------------------------------------------------------------

-- Adds the outline of a glyph to a path. x, y: of the glyph's origin.
local function add_glyph(path, face, glyph_id, x, y, scale_x, scale_y)
	--: is(path, List(Contour)); is(face, Face); is(glyph_id, Number); is(x, Number); is(y, Number); is(scale_x, Number); is(scale_y, Number)
	--: returns()
	for _, contour in ipairs(face.harfbuzz_font:get_outline(glyph_id) or {}) do
		local scaled_contour = {}
		--: is(scaled_contour, Contour)
		for i, point in ipairs(contour) do scaled_contour[i] = { x + point[1] * scale_x, y - point[2] * scale_y, point[3] } end
		path[#path + 1] = scaled_contour
	end
end

--: PositionedItem = { drawn_item = DrawnItem, x = Number, y = Number }

-- For screen readers, if the formula has no text alternative.
local function get_token_texts(element)
	--: is(element, Element)
	--: returns(String)
	local token_texts = {}
	--: is(token_texts, List(String))
	local function collect_token_texts(descendant)
		--: is(descendant, Element)
		--: returns()
		if mathml.is_token_element(descendant.name) then
			local text = get_token_text(descendant)
			-- Ignore the invisible operators U+2061 to U+2064.
			if text ~= "" and not text:find("^\226\129[\161-\164]$") then token_texts[#token_texts + 1] = text end
			return
		end
		for _, child in ipairs(list_rendered_children(descendant)) do collect_token_texts(child) end
	end
	collect_token_texts(element)
	return table.concat(token_texts, " ")
end

local function get_accessible_text(element)
	--: is(element, Element)
	--: returns(String)
	local alternative_text = element.attributes.alttext
	if alternative_text and alternative_text:find("%S") then return alternative_text end
	for _, annotation in ipairs(dom_tree.list_descendant_elements_by_name(element, "annotation")) do
		local encoding = annotation.attributes.encoding or ""
		if encoding:lower():find("tex", 1, true) then return dom_tree.get_text_content(annotation):match("^%s*(.-)%s*$") or "" end
	end
	return get_token_texts(element)
end

-- element: a <math> element. Lays out unknown elements like <mrow>. mathml.find_unsupported_features reports them.
function M.layout_formula(element, options)
	--: is(element, Element); is(options, Options)
	--: returns(FormulaLayout)
	local regular_fonts = options.get_fonts(400, false)
	local face = regular_fonts.primary
	local context = { options = options, face = face, math_font = math_fonts.get_math_font(face), units_per_em = face.units_per_em, fonts_by_style = { ["400"] = regular_fonts }, core_operators = {}, operator_font_sizes = {}, nesting_depth = 0 }
	--: is(context, LayoutContext)
	local is_display = options.is_display
	if is_display == nil then is_display = mathml.get_attribute_value(element, "display") == "block" end
	local box = layout_element(context, element, { font_size = options.font_size_px, math_depth = 0, is_display = is_display, is_cramped = false, is_hidden = false, color = nil }, nil)
	local element_boxes, positioned_items = {}, {}
	--: is(element_boxes, List(ElementBox)); is(positioned_items, List(PositionedItem))
	local function collect_box(child_box, x, y)
		--: is(child_box, Box); is(x, Number); is(y, Number)
		--: returns()
		local box_element = child_box.element
		if box_element then element_boxes[#element_boxes + 1] = { element = box_element, x = x, y = y, width = child_box.width, ascent = child_box.ascent, descent = child_box.descent } end
		if child_box.background_color then positioned_items[#positioned_items + 1] = { drawn_item = { discriminator = "rectangle", x = 0, y = -child_box.ascent, width = child_box.width, height = child_box.ascent + child_box.descent, color = child_box.background_color }, x = x, y = y } end
		for _, drawn_item in ipairs(child_box.drawn_items) do positioned_items[#positioned_items + 1] = { drawn_item = drawn_item, x = x, y = y } end
		for _, child in ipairs(child_box.children) do collect_box(child.box, x + child.x, y + child.y) end
	end
	collect_box(box, 0, 0)
	local function draw(display_list, x, y, color)
		--: is(display_list, DisplayList); is(x, Number); is(y, Number); is(color, Number)
		--: returns()
		for _, positioned_item in ipairs(positioned_items) do
			local drawn_item, left, baseline = positioned_item.drawn_item, x + positioned_item.x, y + positioned_item.y
			local item_color = drawn_item.color or color
			if drawn_item.discriminator == "text" then display_list:text(drawn_item.layout, left + drawn_item.x, baseline + drawn_item.y, item_color)
			elseif drawn_item.discriminator == "rectangle" then display_list:fill(left + drawn_item.x, baseline + drawn_item.y, drawn_item.width, drawn_item.height, item_color)
			elseif drawn_item.discriminator == "glyphs" then
				local path = {}
				--: is(path, List(Contour))
				for _, glyph in ipairs(drawn_item.glyphs) do add_glyph(path, drawn_item.face, glyph.glyph_id, left + drawn_item.x + glyph.x, baseline + drawn_item.y + glyph.y, glyph.scale_x, glyph.scale_y) end
				if #path > 0 then display_list:shape({ path = path }, item_color) end
			else
				local points = {}
				--: is(points, List(Number))
				for i, coordinate in ipairs(drawn_item.points) do points[i] = coordinate + (i % 2 == 1 and left or baseline) end
				display_list:stroke(points, drawn_item.thickness, item_color)
			end
		end
	end
	return { width = box.width, ascent = box.ascent, descent = box.descent, draw = draw, text = get_accessible_text(element), element_boxes = element_boxes }
end

return M
