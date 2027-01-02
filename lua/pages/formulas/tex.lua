-- Converts formulas in TeX, as LaTeX, pandoc and KaTeX support it, to MathML elements.
--
-- Spacing follows TeX: each part of a formula is an atom of a class, and the classes of two adjacent atoms determine the space between them
-- (The TeXbook, chapter 18). MathML takes spaces from its operator dictionary instead, so an operator gets attributes where the two differ.
local mathematical_alphanumerics = require("pages.formulas.mathematical_alphanumerics")
local operators = require("pages.formulas.operators")
local symbols = require("pages.formulas.symbols")
local dom_tree = require("pages.dom_tree")
local utf8 = require("unicode.utf8")

--: local Element = dom_tree.Element

local M = {}

local MAX_NESTING_DEPTH = 60

-- atom_class: "ord", "op", "bin", "rel", "open", "close", "punct", "inner", "middle", or "space" for spaces, which have no class.
-- core_operator: the <mo> that has the spaces around the atom as its attributes.
-- limits: whether scripts go above and below: "always", "never", or "movable" for only in display style.
--: Atom = { atom_class = String, node = Element, core_operator = Optional(Element), limits = String }
-- The properties that an operator needs, which can differ from the dictionary. left_space, right_space: in 1/18 em.
--: OperatorSpacing = { left_space = Number, right_space = Number, form = Optional(String), is_stretchy = Boolean, has_movable_limits = Boolean }
-- math_style: 0 for display, 1 for text, 2 for script, 3 for scriptscript. variant: a value of the mathvariant attribute.
--: ParserStyle = { math_style = Number, variant = Optional(String) }
-- parse_atoms: parses atoms up to the given closing token or one of IS_GROUP_END, and doesn't consume it. Without a closing token, it
-- parses a single atom without its scripts.
--: Parser = { source = String, position = Number, nesting_depth = Number, spacing_by_operator = Map(Element, OperatorSpacing), error_message = Optional(String), parse_atoms = Function({ Parser, ParserStyle, Optional(String) }, { List(Atom) }) }
--: CommandParser = Function({ Parser, ParserStyle }, { Atom })

-- Ends the parsing. Only the first error counts.
local function set_error(parser, error_message)
	--: is(parser, Parser); is(error_message, String)
	--: returns()
	if not parser.error_message then parser.error_message = error_message end
	parser.position = #parser.source + 1
end

-- Tokens ------------------------------------------------------------------------------

local function skip_white_space(parser)
	--: is(parser, Parser)
	--: returns()
	while true do
		local next_position = parser.source:match("^%s+()", parser.position) or parser.source:match("^%%[^\n]*\n?()", parser.position)
		if not next_position then return end
		parser.position = next_position
	end
end

-- Returns the next command, such as "\\foo" or "\\,", or character, and the position after it. Returns nil at the end of the source.
local function peek_token(parser)
	--: is(parser, Parser)
	--: returns(Optional(String), Number)
	skip_white_space(parser)
	local source, position = parser.source, parser.position
	local next_token, next_position = source:match("^(\\%a+)()", position)
	if not next_token then next_token, next_position = source:match("^(\\?[^\128-\191][\128-\191]*)()", position) end
	return next_token, next_position or position
end

local function skip_token(parser, expected_token)
	--: is(parser, Parser); is(expected_token, String)
	--: returns(Boolean)
	local token, next_position = peek_token(parser)
	if token ~= expected_token then return false end
	parser.position = next_position
	return true
end

-- Returns the source between braces, or a single token.
local function read_raw_argument(parser, command_name)
	--: is(parser, Parser); is(command_name, String)
	--: returns(String)
	local token, next_position = peek_token(parser)
	if not token then
		set_error(parser, command_name .. " without an argument")
		return ""
	end
	if token ~= "{" then
		parser.position = next_position
		return token
	end
	local nesting_depth, position = 1, next_position
	while true do
		local found_position = parser.source:find("[\\{}]", position)
		if not found_position then
			set_error(parser, "a { without }")
			return ""
		end
		local character = parser.source:sub(found_position, found_position)
		position = found_position + (character == "\\" and 2 or 1)
		if character == "{" then nesting_depth = nesting_depth + 1 elseif character == "}" then nesting_depth = nesting_depth - 1 end
		if nesting_depth == 0 then
			parser.position = position
			return parser.source:sub(next_position, found_position - 1)
		end
	end
end

-- Returns the source between brackets, or nil if there are none.
local function read_optional_argument(parser)
	--: is(parser, Parser)
	--: returns(Optional(String))
	if peek_token(parser) ~= "[" then return nil end
	local text, next_position = parser.source:match("^%[([^%]]*)%]()", parser.position)
	if text and next_position then parser.position = next_position end
	return text
end

-- Elements ------------------------------------------------------------------------------

local function create_element(name, attributes)
	--: is(name, String); is(attributes, Optional(Map(String, String)))
	--: returns(Element)
	return dom_tree.create_element(name, attributes or {}, -1, "math")
end

local function create_token(name, text, attributes)
	--: is(name, String); is(text, String); is(attributes, Optional(Map(String, String)))
	--: returns(Element)
	local element = create_element(name, attributes)
	dom_tree.append_child(element, dom_tree.create_text(text))
	return element
end

local function create_element_with_children(name, attributes, children)
	--: is(name, String); is(attributes, Optional(Map(String, String))); is(children, List(Element))
	--: returns(Element)
	local element = create_element(name, attributes)
	for _, child in ipairs(children) do dom_tree.append_child(element, child) end
	return element
end

local function create_row(children)
	--: is(children, List(Element))
	--: returns(Element)
	local first_child = children[1]
	if first_child and #children == 1 then return first_child end
	return create_element_with_children("mrow", nil, children)
end

local function format_em(value)
	--: is(value, Number)
	--: returns(String)
	return (("%.4f"):format(value):gsub("0+$", ""):gsub("%.$", "")) .. "em"
end
local function create_space(width)
	--: is(width, Number)
	--: returns(Element)
	return create_element("mspace", { width = format_em(width) })
end

local function create_atom(atom_class, node, core_operator, limits)
	--: is(atom_class, String); is(node, Element); is(core_operator, Optional(Element)); is(limits, Optional(String))
	--: returns(Atom)
	return { atom_class = atom_class, node = node, core_operator = core_operator, limits = limits or "never" }
end

local function create_operator_atom(parser, atom_class, text, form)
	--: is(parser, Parser); is(atom_class, String); is(text, String); is(form, Optional(String))
	--: returns(Atom)
	local element = create_token("mo", text)
	parser.spacing_by_operator[element] = { left_space = 0, right_space = 0, form = form, is_stretchy = false, has_movable_limits = false }
	return create_atom(atom_class, element, element, nil)
end

local function create_stretchy_atom(parser, atom_class, text, form)
	--: is(parser, Parser); is(atom_class, String); is(text, String); is(form, Optional(String))
	--: returns(Atom)
	local atom = create_operator_atom(parser, atom_class, text, form)
	local spacing = parser.spacing_by_operator[atom.node]
	if spacing then spacing.is_stretchy = true end
	return atom
end

-- The table in chapter 18 of The TeXbook: the space between an atom of the first class and an atom of the second, in 1/18 em. Negative
-- numbers stand for spaces that scripts don't have.
local SPACES_BETWEEN_CLASSES = {
	ord = { op = 3, bin = -4, rel = -5, inner = -3 }, op = { ord = 3, op = 3, rel = -5, inner = -3 }, bin = { ord = -4, op = -4, open = -4, inner = -4 }, rel = { ord = -5, op = -5, open = -5, inner = -5 }, open = {},
	close = { op = 3, bin = -4, rel = -5, inner = -3 }, punct = { ord = -3, op = -3, rel = -3, open = -3, close = -3, punct = -3, inner = -3 }, inner = { ord = -3, op = 3, bin = -4, rel = -5, open = -3, punct = -3, inner = -3 },
}
--: is(SPACES_BETWEEN_CLASSES, Map(String, Map(String, Number)))
-- After an atom of the first classes, or before one of the second classes, a binary operator becomes an ordinary atom.
local PRECEDES_PREFIX_OPERATOR, FOLLOWS_POSTFIX_OPERATOR = { bin = true, op = true, rel = true, open = true, punct = true, middle = true }, { rel = true, close = true, punct = true, middle = true }
--: is(PRECEDES_PREFIX_OPERATOR, Set(String)); is(FOLLOWS_POSTFIX_OPERATOR, Set(String))

-- Returns the elements of the atoms, with the spaces between them. Changes the atom_class of binary operators that become ordinary atoms.
local function add_spaces(parser, parser_style, atoms, preceding_class)
	--: is(parser, Parser); is(parser_style, ParserStyle); is(atoms, List(Atom)); is(preceding_class, Optional(String))
	--: returns(List(Element))
	local last_atom = nil
	--: is(last_atom, Optional(Atom))
	for _, atom in ipairs(atoms) do
		if atom.atom_class ~= "space" then
			local last_class = last_atom and last_atom.atom_class or preceding_class
			if atom.atom_class == "bin" and (not last_class or PRECEDES_PREFIX_OPERATOR[last_class]) then atom.atom_class = "ord" end
			if last_atom and last_atom.atom_class == "bin" and FOLLOWS_POSTFIX_OPERATOR[atom.atom_class] then last_atom.atom_class = "ord" end
			last_atom = atom
		end
	end
	if last_atom and last_atom.atom_class == "bin" then last_atom.atom_class = "ord" end
	last_atom = nil
	local elements = {}
	--: is(elements, List(Element))
	for _, atom in ipairs(atoms) do
		if atom.atom_class ~= "space" then
			local left_class, right_class = last_atom and last_atom.atom_class or preceding_class, atom.atom_class
			if left_class == "middle" then left_class = "open" end
			if right_class == "middle" then right_class = "close" end
			local spaces_after_left = left_class and SPACES_BETWEEN_CLASSES[left_class]
			local space_width = spaces_after_left and spaces_after_left[right_class] or 0
			if space_width < 0 then space_width = parser_style.math_style >= 2 and 0 or -space_width end
			local left_spacing, right_spacing = last_atom and last_atom.core_operator and parser.spacing_by_operator[last_atom.core_operator], atom.core_operator and parser.spacing_by_operator[atom.core_operator]
			if space_width > 0 then
				if right_spacing and (not left_spacing or right_class == "rel" or right_class == "bin") then right_spacing.left_space = space_width
				elseif left_spacing then left_spacing.right_space = space_width
				else elements[#elements + 1] = create_space(space_width / 18) end
			end
			last_atom = atom
		end
		elements[#elements + 1] = atom.node
	end
	return elements
end

local function with_math_style(parser_style, math_style)
	--: is(parser_style, ParserStyle); is(math_style, Number)
	--: returns(ParserStyle)
	return { math_style = math.min(3, math_style), variant = parser_style.variant }
end
local function with_variant(parser_style, variant)
	--: is(parser_style, ParserStyle); is(variant, Optional(String))
	--: returns(ParserStyle)
	return { math_style = parser_style.math_style, variant = variant }
end
local function get_script_style(parser_style) --: is(parser_style, ParserStyle)
	--: returns(ParserStyle)
	return with_math_style(parser_style, parser_style.math_style < 2 and 2 or 3)
end

-- Letters ------------------------------------------------------------------------------

local function is_letter(code_point)
	--: is(code_point, Number)
	--: returns(Boolean)
	return code_point >= 0x41 and code_point <= 0x5A or code_point >= 0x61 and code_point <= 0x7A or code_point >= 0xC0 and code_point <= 0x24F and code_point ~= 0xD7 and code_point ~= 0xF7 or code_point >= 0x370 and code_point <= 0x52F or code_point >= 0x2135 and code_point <= 0x2138 or
		code_point >= 0x1D400 and code_point <= 0x1D7CB
end

-- An <mi> with a single letter is italic by default, so it gets mathvariant="normal" if a variant was chosen.
local function create_letter_token(element_name, text, variant)
	--: is(element_name, String); is(text, String); is(variant, Optional(String))
	--: returns(Element)
	local code_points, characters = utf8.decode_lossy(text), {}
	--: is(characters, List(String))
	local first_code_point = 0
	for i, code_point in ipairs(code_points) do
		local styled_code_point = variant and mathematical_alphanumerics.get_styled_code_point(code_point, variant) or code_point
		-- There are no italic digits, but bold ones.
		if styled_code_point == code_point and variant and variant:find("bold", 1, true) then styled_code_point = mathematical_alphanumerics.get_styled_code_point(code_point, "bold") end
		characters[i] = utf8.encode_code_point(styled_code_point)
		if i == 1 then first_code_point = styled_code_point end
	end
	local needs_mathvariant = element_name == "mi" and #code_points == 1 and mathematical_alphanumerics.get_styled_code_point(first_code_point, "italic") ~= first_code_point
	return create_token(element_name, table.concat(characters), variant and needs_mathvariant and { mathvariant = "normal" } or nil)
end

-- Atoms ------------------------------------------------------------------------------

local function parse_atoms_until(parser, parser_style, closing_token)
	--: is(parser, Parser); is(parser_style, ParserStyle); is(closing_token, Optional(String))
	--: returns(List(Atom))
	return parser.parse_atoms(parser, parser_style, closing_token)
end

-- Parses a group or a single atom.
local function parse_argument_atoms(parser, parser_style, command_name)
	--: is(parser, Parser); is(parser_style, ParserStyle); is(command_name, String)
	--: returns(List(Atom))
	local next_token, next_position = peek_token(parser)
	if next_token == "{" then
		parser.position = next_position
		local atoms = parse_atoms_until(parser, parser_style, "}")
		if not skip_token(parser, "}") then set_error(parser, "a { without }") end
		return atoms
	end
	if not next_token or next_token == "}" or next_token == "&" or next_token == "\\\\" or next_token == "^" or next_token == "_" then
		set_error(parser, command_name .. " without an argument")
		return {}
	end
	if next_token:find("^%d$") then
		parser.position = next_position
		return { create_atom("ord", create_letter_token("mn", next_token, parser_style.variant), nil, nil) }
	end
	return parse_atoms_until(parser, parser_style, nil)
end

local function parse_argument(parser, parser_style, command_name)
	--: is(parser, Parser); is(parser_style, ParserStyle); is(command_name, String)
	--: returns(Element)
	return create_row(add_spaces(parser, parser_style, parse_argument_atoms(parser, parser_style, command_name), nil))
end

-- A single atom keeps its class. Several become one ordinary atom.
local function parse_argument_atom(parser, parser_style, command_name)
	--: is(parser, Parser); is(parser_style, ParserStyle); is(command_name, String)
	--: returns(Atom)
	local atoms = parse_argument_atoms(parser, parser_style, command_name)
	local only_atom = atoms[1]
	if only_atom and #atoms == 1 and only_atom.atom_class ~= "space" then return only_atom end
	return create_atom("ord", create_row(add_spaces(parser, parser_style, atoms, nil)), nil, nil)
end

-- Parses what can follow an atom: ^, _, primes, \limits and \nolimits.
local function parse_scripts(parser, parser_style, atom)
	--: is(parser, Parser); is(parser_style, ParserStyle); is(atom, Atom)
	--: returns(Atom)
	local subscript, superscript, prime_count = nil, nil, 0
	--: is(subscript, Optional(Element)); is(superscript, Optional(Element))
	while true do
		local next_token, next_position = peek_token(parser)
		if next_token == "^" then
			parser.position = next_position
			if superscript then set_error(parser, "double superscript") end
			superscript = parse_argument(parser, get_script_style(parser_style), "^")
		elseif next_token == "_" then
			parser.position = next_position
			if subscript then set_error(parser, "double subscript") end
			subscript = parse_argument(parser, get_script_style(parser_style), "_")
		elseif next_token == "'" or next_token == "’" then
			if superscript then set_error(parser, "double superscript") end
			parser.position, prime_count = next_position, prime_count + 1
		elseif next_token == "\\limits" or next_token == "\\nolimits" then
			if atom.atom_class ~= "op" then set_error(parser, "\\limits not after an operator") end
			parser.position = next_position
			atom.limits = next_token == "\\limits" and "always" or "never"
		else break end
	end
	if prime_count > 0 then
		local prime_text = prime_count == 1 and "′" or prime_count == 2 and "″" or prime_count == 3 and "‴" or prime_count == 4 and "⁗" or ("′"):rep(prime_count)
		local prime_atom = create_operator_atom(parser, "ord", prime_text, nil)
		superscript = superscript and create_row({ prime_atom.node, superscript }) or prime_atom.node
	end
	local spacing, limits = atom.core_operator and parser.spacing_by_operator[atom.core_operator], atom.limits
	if spacing then spacing.has_movable_limits = limits == "movable" end
	if not subscript and not superscript then return atom end
	-- Only an <mo> has the attribute movablelimits. For other atoms, the style decides now.
	local is_above_and_below = limits == "always" or limits == "movable" and (spacing ~= nil or parser_style.math_style == 0)
	local element_name = is_above_and_below and (subscript and superscript and "munderover" or subscript and "munder" or "mover") or subscript and superscript and "msubsup" or subscript and "msub" or "msup"
	local node = create_element(element_name)
	dom_tree.append_child(node, atom.node)
	if subscript then dom_tree.append_child(node, subscript) end
	if superscript then dom_tree.append_child(node, superscript) end
	return create_atom(atom.atom_class, node, atom.core_operator, nil)
end

local function create_symbol_atom(parser, parser_style, symbol_class, text)
	--: is(parser, Parser); is(parser_style, ParserStyle); is(symbol_class, String); is(text, String)
	--: returns(Atom)
	if symbol_class == "letter" then return create_atom("ord", create_letter_token("mi", text, parser_style.variant), nil, nil) end
	if symbol_class == "upright" then return create_atom("ord", create_letter_token("mi", text, parser_style.variant or "normal"), nil, nil) end
	if symbol_class == "inner" then return create_atom("inner", create_token("mi", text), nil, nil) end
	if symbol_class == "function" then return create_atom("op", create_token("mi", text), nil, nil) end
	if symbol_class == "op" or symbol_class == "limit" or symbol_class == "integral" then
		local atom = create_operator_atom(parser, "op", text, nil)
		if symbol_class ~= "integral" then atom.limits = "movable" end
		return atom
	end
	return create_operator_atom(parser, symbol_class, text, symbol_class == "open" and "prefix" or symbol_class == "close" and "postfix" or nil)
end

-- The operator dictionary determines the class of other characters.
local CLASS_BY_CHARACTER = { ["+"] = "bin", ["-"] = "bin", ["*"] = "bin", ["="] = "rel", ["<"] = "rel", [">"] = "rel", [":"] = "rel", ["("] = "open", ["["] = "open", [")"] = "close", ["]"] = "close", ["!"] = "close", ["?"] = "close",
	[","] = "punct", [";"] = "punct", ["/"] = "ord", ["|"] = "bar", ["."] = "upright", ["\""] = "upright", ["@"] = "upright", ["`"] = "upright" }
--: is(CLASS_BY_CHARACTER, Map(String, String))

local function create_character_atom(parser, parser_style, text)
	--: is(parser, Parser); is(parser_style, ParserStyle); is(text, String)
	--: returns(Atom)
	local symbol_class = CLASS_BY_CHARACTER[text]
	if symbol_class then
		if symbol_class == "bar" then return create_operator_atom(parser, "ord", "|", "prefix") end
		return create_symbol_atom(parser, parser_style, symbol_class, text == "-" and "−" or text == "*" and "∗" or text)
	end
	local code_point = utf8.decode_lossy(text)[1] or 0
	if is_letter(code_point) then
		return create_symbol_atom(parser, parser_style, code_point >= 0x391 and code_point <= 0x3A9 and "upright" or "letter", text)
	end
	local infix, prefix, postfix = operators.find_properties(text, "infix"), operators.find_properties(text, "prefix"), operators.find_properties(text, "postfix")
	if prefix and prefix.is_large then return create_symbol_atom(parser, parser_style, prefix.has_movable_limits and "op" or "integral", text) end
	if infix then return create_symbol_atom(parser, parser_style, infix.left_space == 5 and "rel" or infix.left_space > 0 and "bin" or infix.right_space > 0 and "punct" or "ord", text) end
	if prefix and prefix.is_stretchy then return create_symbol_atom(parser, parser_style, "open", text) end
	if postfix and postfix.is_stretchy then return create_symbol_atom(parser, parser_style, "close", text) end
	return create_atom("ord", create_letter_token("mi", text, parser_style.variant or "normal"), nil, nil)
end

-- Text ------------------------------------------------------------------------------

local CSS_BY_TEXT_COMMAND = { textbf = "font-weight: bold", textit = "font-style: italic", emph = "font-style: italic", textsl = "font-style: italic", textmd = "", textup = "", text = "", textrm = "", textnormal = "", mbox = "", hbox = "" }
--: is(CSS_BY_TEXT_COMMAND, Map(String, String))
local VARIANT_BY_TEXT_COMMAND = { texttt = "monospace", textsf = "sans-serif" }
--: is(VARIANT_BY_TEXT_COMMAND, Map(String, String))
local CHARACTERS_IN_TEXT = { ["\\%"] = "%", ["\\$"] = "$", ["\\&"] = "&", ["\\#"] = "#", ["\\_"] = "_", ["\\{"] = "{", ["\\}"] = "}", ["\\ "] = " ", ["\\,"] = "\226\128\137", ["\\;"] = "\226\128\133", ["\\:"] = "\226\128\133", ["\\!"] = "",
	["\\quad"] = "\226\128\131", ["\\qquad"] = "\226\128\131\226\128\131", ["\\ldots"] = "…", ["\\dots"] = "…", ["\\textbackslash"] = "\\", ["\\textendash"] = "–", ["\\textemdash"] = "—", ["~"] = "\194\160",
	["\\S"] = "§", ["\\P"] = "¶", ["\\degree"] = "°", ["\\textdegree"] = "°", ["\\ss"] = "ß" }
--: is(CHARACTERS_IN_TEXT, Map(String, String))

-- Parses text and the formulas in it, up to and including its "}". Adds <mtext> and other elements to elements.
local function parse_text(parser, parser_style, css, variant, elements)
	--: is(parser, Parser); is(parser_style, ParserStyle); is(css, String); is(variant, Optional(String)); is(elements, List(Element))
	--: returns()
	local parts = {}
	--: is(parts, List(String))
	local function add_pending_text()
		--: returns()
		-- White space at the ends of a token is removed, except no-break spaces.
		local text = table.concat(parts):gsub("%s+", " "):gsub("^ ", "\194\160"):gsub(" $", "\194\160"):gsub("``", "“"):gsub("''", "”"):gsub("%-%-%-", "—"):gsub("%-%-", "–"):gsub("'", "’"):gsub("`", "‘")
		parts = {}
		if text == "" then return end
		if variant then
			local styled_characters = {}
			--: is(styled_characters, List(String))
			for i, code_point in ipairs(utf8.decode_lossy(text)) do styled_characters[i] = utf8.encode_code_point(mathematical_alphanumerics.get_styled_code_point(code_point, variant)) end
			text = table.concat(styled_characters)
		end
		elements[#elements + 1] = create_token("mtext", text, css ~= "" and { style = css } or nil)
	end
	parser.nesting_depth = parser.nesting_depth + 1
	if parser.nesting_depth > MAX_NESTING_DEPTH then set_error(parser, ("more than %d nested groups"):format(MAX_NESTING_DEPTH)) end
	while true do
		local source, position = parser.source, parser.position
		local next_token, next_position = source:match("^(\\%a+)%s*()", position)
		if not next_token then next_token, next_position = source:match("^(\\?[^\128-\191][\128-\191]*)()", position) end
		if not next_token or not next_position then
			set_error(parser, "a { without }")
			break
		end
		parser.position = next_position
		local text_character, command_name = CHARACTERS_IN_TEXT[next_token], next_token:match("^\\(%a+)$") or ""
		if text_character then parts[#parts + 1] = text_character
		elseif next_token == "}" then break
		elseif next_token == "{" then
			add_pending_text()
			parse_text(parser, parser_style, css, variant, elements)
		elseif next_token == "$" or next_token == "\\(" then
			add_pending_text()
			local closing_token = next_token == "$" and "$" or "\\)"
			local inner_style = with_math_style(parser_style, math.max(1, parser_style.math_style))
			elements[#elements + 1] = create_row(add_spaces(parser, inner_style, parse_atoms_until(parser, inner_style, closing_token), nil))
			if not skip_token(parser, closing_token) then set_error(parser, "unclosed $ in text") end
		elseif CSS_BY_TEXT_COMMAND[command_name] or VARIANT_BY_TEXT_COMMAND[command_name] then
			add_pending_text()
			if not skip_token(parser, "{") then set_error(parser, next_token) end
			local command_css = CSS_BY_TEXT_COMMAND[command_name] or ""
			parse_text(parser, parser_style, css ~= "" and command_css ~= "" and css ~= command_css and css .. "; " .. command_css or command_css ~= "" and command_css or css, VARIANT_BY_TEXT_COMMAND[command_name] or variant, elements)
		elseif next_token:sub(1, 1) == "\\" then
			set_error(parser, next_token)
			break
		else parts[#parts + 1] = next_token end
	end
	add_pending_text()
	parser.nesting_depth = parser.nesting_depth - 1
end

-- Tables ------------------------------------------------------------------------------

-- css: the declarations of its cells. preceding_class: the class of the atom that counts as the one before the first atom of a cell.
--: Column = { css = String, preceding_class = Optional(String) }
-- get_column: returns nil if there can't be so many columns.
--: Table = { parser_style = ParserStyle, attributes = Map(String, String), get_column = Function({ Number }, { Optional(Column) }) }

-- For a font size of 10 pt.
local EM_PER_UNIT = { em = 1, ex = 0.431, mu = 1 / 18, pt = 0.1, pc = 1.2, px = 0.075, mm = 0.2845, cm = 2.845, ["in"] = 7.227, sp = 0.1 / 65536, bp = 0.10037 }
--: is(EM_PER_UNIT, Map(String, Number))
-- Returns em.
local function parse_length(text)
	--: is(text, String)
	--: returns(Optional(Number))
	local number, unit = text:match("^%s*([+-]?%s*%d*%.?%d*)%s*(%a%a)")
	local em_per_unit, number_value = unit and EM_PER_UNIT[unit], number and tonumber((number:gsub("%s", "")))
	return em_per_unit and number_value and number_value * em_per_unit
end

-- Parses rows up to the closing token, and doesn't consume it.
local function parse_table(parser, table_format, closing_token)
	--: is(parser, Parser); is(table_format, Table); is(closing_token, String)
	--: returns(Element)
	local element = create_element("mtable", table_format.attributes)
	local has_line_above = false
	while true do
		while skip_token(parser, "\\hline") do has_line_above = true end
		local row, has_content, column_index = create_element("mtr"), false, 0
		while true do
			column_index = column_index + 1
			local column = table_format.get_column(column_index)
			if not column then
				set_error(parser, "too many columns")
				break
			end
			local atoms = parse_atoms_until(parser, table_format.parser_style, closing_token)
			local cell = create_element("mtd", (column.css ~= "" or has_line_above) and { style = column.css .. (has_line_above and (column.css ~= "" and "; " or "") .. "border-top: 0.05em solid" or "") } or nil)
			for _, cell_child in ipairs(add_spaces(parser, table_format.parser_style, atoms, column.preceding_class)) do dom_tree.append_child(cell, cell_child) end
			has_content = has_content or #atoms > 0
			dom_tree.append_child(row, cell)
			if not skip_token(parser, "&") then break end
			has_content = true
		end
		local has_next_row = skip_token(parser, "\\\\") or skip_token(parser, "\\cr") or skip_token(parser, "\\newline")
		if has_next_row then
			skip_token(parser, "*")
			read_optional_argument(parser)
		end
		-- A \\ at the end doesn't start another row.
		if has_content or has_next_row then dom_tree.append_child(element, row)
		elseif has_line_above then
			local last_row = element.child_nodes[#element.child_nodes]
			if last_row and last_row.discriminator == "element" then
				for _, cell in ipairs(dom_tree.list_descendant_elements_by_name(last_row, "mtd")) do
					if cell.parent == last_row then
						local css = cell.attributes.style
						cell.attributes.style = (css and css .. "; " or "") .. "border-bottom: 0.05em solid"
					end
				end
			else return element
			end
		end
		if not has_next_row then return element end
		has_line_above = false
	end
end

-- The content of a MathML cell is a block. In Chromium, only -webkit-right aligns that.
local ALIGN_LEFT, ALIGN_RIGHT = "text-align: left", "text-align: right; text-align: -webkit-right"
local CSS_BY_ALIGNMENT = { left = ALIGN_LEFT, right = ALIGN_RIGHT }
--: is(CSS_BY_ALIGNMENT, Map(String, String))
local NO_CELL_PADDING = "padding-left: 0; padding-right: 0"

-- Columns are alternately aligned to the right and to the left, with a space after each pair.
local function get_aligned_column(index)
	--: is(index, Number)
	--: returns(Optional(Column))
	if index % 2 == 0 then return { css = "text-align: left; " .. NO_CELL_PADDING, preceding_class = "ord" } end
	return { css = "text-align: right; text-align: -webkit-right; padding-left: " .. (index == 1 and "0" or "2em") .. "; padding-right: 0", preceding_class = nil }
end
local function get_centered_column()
	--: returns(Optional(Column))
	return { css = "", preceding_class = nil }
end
local function get_only_column(index)
	--: is(index, Number)
	--: returns(Optional(Column))
	if index > 1 then return nil end
	return { css = NO_CELL_PADDING, preceding_class = nil }
end
local function get_left_column(index)
	--: is(index, Number)
	--: returns(Optional(Column))
	return { css = "text-align: left" .. (index == 1 and "; padding-left: 0.1em" or ""), preceding_class = nil }
end

-- column_specification: the argument of \begin{array}.
local function parse_columns(parser, column_specification)
	--: is(parser, Parser); is(column_specification, String)
	--: returns(List(Column))
	local columns, border_css = {}, ""
	--: is(columns, List(Column))
	local position = 1
	while position <= #column_specification do
		local specifier = column_specification:sub(position, position)
		local alignment = specifier == "l" and "left" or specifier == "r" and "right" or specifier == "c" and "" or nil
		position = position + 1
		if alignment then
			columns[#columns + 1] = { css = (alignment ~= "" and CSS_BY_ALIGNMENT[alignment] or "") .. (border_css ~= "" and (alignment ~= "" and "; " or "") .. border_css or ""), preceding_class = nil }
			border_css = ""
		elseif specifier == "|" then
			local last_column = columns[#columns]
			if column_specification:find("[lcr]", position) then border_css = "border-left: 0.05em solid"
			elseif last_column then last_column.css = (last_column.css ~= "" and last_column.css .. "; " or "") .. "border-right: 0.05em solid" end
		elseif column_specification:find("^@{}", position - 1) then position = position + 2
		elseif not specifier:find("%s") then
			set_error(parser, "\\begin{array}{" .. column_specification .. "}")
			break
		end
	end
	return columns
end

--: Environment = { get_column = Function({ Number }, { Optional(Column) }), opening_delimiter = String, closing_delimiter = String, math_style = Number }
local ENVIRONMENTS = {
	matrix = { get_column = get_centered_column, opening_delimiter = "", closing_delimiter = "", math_style = 1 }, pmatrix = { get_column = get_centered_column, opening_delimiter = "(", closing_delimiter = ")", math_style = 1 }, bmatrix = { get_column = get_centered_column, opening_delimiter = "[", closing_delimiter = "]", math_style = 1 },
	Bmatrix = { get_column = get_centered_column, opening_delimiter = "{", closing_delimiter = "}", math_style = 1 }, vmatrix = { get_column = get_centered_column, opening_delimiter = "|", closing_delimiter = "|", math_style = 1 }, Vmatrix = { get_column = get_centered_column, opening_delimiter = "‖", closing_delimiter = "‖", math_style = 1 },
	smallmatrix = { get_column = function() return { css = "padding: 0.2ex 0.2em", preceding_class = nil } end, opening_delimiter = "", closing_delimiter = "", math_style = 2 },
	cases = { get_column = get_left_column, opening_delimiter = "{", closing_delimiter = "", math_style = 1 }, dcases = { get_column = get_left_column, opening_delimiter = "{", closing_delimiter = "", math_style = 0 }, rcases = { get_column = get_left_column, opening_delimiter = "", closing_delimiter = "}", math_style = 1 },
	drcases = { get_column = get_left_column, opening_delimiter = "", closing_delimiter = "}", math_style = 0 }, gathered = { get_column = get_only_column, opening_delimiter = "", closing_delimiter = "", math_style = 0 }, aligned = { get_column = get_aligned_column, opening_delimiter = "", closing_delimiter = "", math_style = 0 },
	array = { get_column = get_centered_column, opening_delimiter = "", closing_delimiter = "", math_style = 1 }, subarray = { get_column = get_only_column, opening_delimiter = "", closing_delimiter = "", math_style = 1 },
}
--: is(ENVIRONMENTS, Map(String, Environment))
for name, equivalent_name in pairs({ align = "aligned", ["align*"] = "aligned", alignat = "aligned", ["alignat*"] = "aligned", alignedat = "aligned", split = "aligned", flalign = "aligned", ["flalign*"] = "aligned", eqnarray = "aligned",
	["eqnarray*"] = "aligned", gather = "gathered", ["gather*"] = "gathered", equation = "gathered", ["equation*"] = "gathered", multline = "gathered", ["multline*"] = "gathered", displaymath = "gathered",
	darray = "array" }) do ENVIRONMENTS[name] = ENVIRONMENTS[equivalent_name] end

local function parse_environment(parser, parser_style)
	--: is(parser, Parser); is(parser_style, ParserStyle)
	local name = read_raw_argument(parser, "\\begin")
	local known_environment = ENVIRONMENTS[name]
	if not known_environment then
		set_error(parser, "\\begin{" .. name .. "}")
		return create_atom("ord", create_element("mrow"), nil, nil)
	end
	local get_column = known_environment.get_column
	if name == "array" or name == "darray" or name == "subarray" then
		read_optional_argument(parser)
		local columns = parse_columns(parser, read_raw_argument(parser, "\\begin{" .. name .. "}"))
		if name ~= "subarray" then get_column = function(index) return columns[index] end end
	elseif name:find("alignat", 1, true) or name:find("alignedat", 1, true) then read_raw_argument(parser, "\\begin{" .. name .. "}")
	elseif name == "eqnarray" or name == "eqnarray*" then
		get_column = function(index)
			--: is(index, Number)
			--: returns(Optional(Column))
			if index > 3 then return nil end
			return { css = (index == 1 and ALIGN_RIGHT .. "; " or index == 3 and ALIGN_LEFT .. "; " or "") .. NO_CELL_PADDING, preceding_class = index > 1 and "ord" or nil }
		end
	elseif known_environment.math_style == 0 then read_optional_argument(parser) end
	local is_small = name == "smallmatrix"
	local math_style = name == "darray" and 0 or known_environment.math_style
	local element = parse_table(parser, { parser_style = with_math_style(parser_style, math.max(math_style, parser_style.math_style >= 2 and parser_style.math_style or 0)), attributes = math_style == 0 and { displaystyle = "true" } or {}, get_column = get_column }, "\\end")
	if not skip_token(parser, "\\end") or read_raw_argument(parser, "\\end") ~= name then set_error(parser, "\\begin{" .. name .. "} without \\end") end
	if is_small then element = create_element_with_children("mstyle", { scriptlevel = "1" }, { element }) end
	if known_environment.opening_delimiter == "" and known_environment.closing_delimiter == "" then return create_atom("ord", element, nil, nil) end
	local children = {}
	--: is(children, List(Element))
	if known_environment.opening_delimiter ~= "" then children[#children + 1] = create_stretchy_atom(parser, "open", known_environment.opening_delimiter, "prefix").node end
	children[#children + 1] = element
	if known_environment.closing_delimiter ~= "" then children[#children + 1] = create_stretchy_atom(parser, "close", known_environment.closing_delimiter, "postfix").node end
	return create_atom((name:find("cases", 1, true)) and "ord" or "inner", create_element_with_children("mrow", nil, children), nil, nil)
end
--: is(parse_environment, CommandParser)

-- Commands ------------------------------------------------------------------------------

local DELIMITERS = { ["<"] = "⟨", [">"] = "⟩", ["/"] = "/", ["|"] = "|", ["("] = "(", [")"] = ")", ["["] = "[", ["]"] = "]", ["."] = "" }
--: is(DELIMITERS, Map(String, String))
for name in ("{ } | lbrace rbrace lbrack rbrack langle rangle lfloor rfloor lceil rceil lgroup rgroup lmoustache rmoustache lvert rvert lVert rVert vert Vert ulcorner urcorner llcorner lrcorner llbracket rrbracket backslash " ..
	"uparrow downarrow updownarrow Uparrow Downarrow Updownarrow"):gmatch("%S+") do
	local symbol = symbols[name]
	if symbol then DELIMITERS["\\" .. name] = symbol.text end
end

local function parse_delimiter(parser, command_name)
	--: is(parser, Parser); is(command_name, String)
	--: returns(String)
	local next_token, next_position = peek_token(parser)
	local text = next_token and (DELIMITERS[next_token] or (operators.find_properties(next_token, "prefix") or operators.find_properties(next_token, "postfix")) and next_token)
	if not text then
		set_error(parser, command_name .. (next_token and " " .. next_token or " without a delimiter"))
		return ""
	end
	parser.position = next_position
	return text
end

local COMMANDS = {}
--: is(COMMANDS, Map(String, CommandParser))

-- Creates an <mstyle> with the attributes for a math style.
local function create_styled_element(math_style, children)
	--: is(math_style, Number); is(children, List(Element))
	--: returns(Element)
	return create_element_with_children("mstyle", { displaystyle = math_style == 0 and "true" or "false", scriptlevel = tostring(math.max(0, math_style - 1)) }, children)
end

-- line_thickness: without it, that of the font. math_style: without it, that of the formula around it.
local function parse_fraction(parser, parser_style, command_name, line_thickness, math_style)
	--: is(parser, Parser); is(parser_style, ParserStyle); is(command_name, String); is(line_thickness, Optional(String)); is(math_style, Optional(Number))
	--: returns(Element)
	local fraction_style = with_math_style(parser_style, math_style or parser_style.math_style)
	local child_style = with_math_style(fraction_style, fraction_style.math_style + 1)
	local numerator = parse_argument(parser, child_style, command_name)
	local node = create_element_with_children("mfrac", line_thickness and { linethickness = line_thickness } or nil, { numerator, parse_argument(parser, child_style, command_name) })
	if math_style and math_style ~= parser_style.math_style then node = create_styled_element(math_style, { node }) end
	return node
end
for name, style in pairs({ frac = -1, dfrac = 0, cfrac = 0, tfrac = 1 }) do
	COMMANDS[name] = function(parser, parser_style)
		if name == "cfrac" then read_optional_argument(parser) end
		return create_atom("ord", parse_fraction(parser, parser_style, "\\" .. name, nil, style >= 0 and style or nil), nil, nil)
	end
end

local function add_delimiters(parser, opening_delimiter, node, closing_delimiter)
	--: is(parser, Parser); is(opening_delimiter, String); is(node, Element); is(closing_delimiter, String)
	--: returns(Element)
	return create_element_with_children("mrow", nil, { create_stretchy_atom(parser, "open", opening_delimiter, "prefix").node, node, create_stretchy_atom(parser, "close", closing_delimiter, "postfix").node })
end
for name, style in pairs({ binom = -1, dbinom = 0, tbinom = 1 }) do
	COMMANDS[name] = function(parser, parser_style) return create_atom("ord", add_delimiters(parser, "(", parse_fraction(parser, parser_style, "\\" .. name, "0", style >= 0 and style or nil), ")"), nil, nil) end
end

function COMMANDS.sqrt(parser, parser_style)
	local degree = nil
	--: is(degree, Optional(Element))
	if skip_token(parser, "[") then
		local degree_style = with_math_style(parser_style, 3)
		degree = create_row(add_spaces(parser, degree_style, parse_atoms_until(parser, degree_style, "]"), nil))
		if not skip_token(parser, "]") then set_error(parser, "\\sqrt[ without ]") end
	end
	if degree then return create_atom("ord", create_element_with_children("mroot", nil, { parse_argument(parser, parser_style, "\\sqrt"), degree }), nil, nil) end
	return create_atom("ord", create_element_with_children("msqrt", nil, add_spaces(parser, parser_style, parse_argument_atoms(parser, parser_style, "\\sqrt"), nil)), nil, nil)
end

function COMMANDS.left(parser, parser_style)
	local atoms, opening_delimiter = {}, parse_delimiter(parser, "\\left")
	--: is(atoms, List(Atom))
	-- The delimiter "." is invisible, but affects the spaces.
	atoms[1] = opening_delimiter ~= "" and create_stretchy_atom(parser, "open", opening_delimiter, "prefix") or create_atom("open", create_element("mrow"), nil, nil)
	while true do
		for _, item in ipairs(parse_atoms_until(parser, parser_style, "\\right")) do atoms[#atoms + 1] = item end
		if skip_token(parser, "\\middle") then
			atoms[#atoms + 1] = create_stretchy_atom(parser, "middle", parse_delimiter(parser, "\\middle"), "prefix")
		else
			if not skip_token(parser, "\\right") then
				set_error(parser, "\\left without \\right")
				break
			end
			local closing_delimiter = parse_delimiter(parser, "\\right")
			atoms[#atoms + 1] = closing_delimiter ~= "" and create_stretchy_atom(parser, "close", closing_delimiter, "postfix") or create_atom("close", create_element("mrow"), nil, nil)
			break
		end
	end
	local children = {}
	--: is(children, List(Element))
	for _, item in ipairs(add_spaces(parser, parser_style, atoms, nil)) do
		if item.name ~= "mrow" or #item.child_nodes > 0 then children[#children + 1] = item end
	end
	return create_atom("inner", create_element_with_children("mrow", nil, children), nil, nil)
end

for name, size in pairs({ big = 1.2, Big = 1.8, bigg = 2.4, Bigg = 3 }) do
	for ending, class in pairs({ [""] = "ord", l = "open", r = "close", m = "rel" }) do
		COMMANDS[name .. ending] = function(parser)
			local text = parse_delimiter(parser, "\\" .. name .. ending)
			if text == "" then return create_atom(class, create_element("mrow"), nil, nil) end
			local atom = create_stretchy_atom(parser, class, text, class == "close" and "postfix" or "prefix")
			atom.node.attributes.minsize, atom.node.attributes.maxsize = format_em(size), format_em(size)
			return atom
		end
	end
end

for name, width in pairs({ [","] = 3, thinspace = 3, [":"] = 4, [">"] = 4, medspace = 4, [";"] = 5, thickspace = 5, ["!"] = -3, negthinspace = -3, negmedspace = -4, negthickspace = -5, enspace = 9, enskip = 9, quad = 18, qquad = 36,
	[" "] = 6, space = 6, ["\n"] = 6, nobreakspace = 6 }) do
	COMMANDS[name] = function()
		if width >= 0 then return create_atom("space", create_space(width / 18), nil, nil) end
		-- The width of <mspace> can't be negative.
		return create_atom("space", create_element("mspace", { style = "margin-left: " .. format_em(width / 18) }), nil, nil)
	end
end
for _, name in ipairs({ "hspace", "mspace", "kern", "mkern", "hskip", "mskip" }) do
	COMMANDS[name] = function(parser)
		local text = nil
		--: is(text, Optional(String))
		if name:find("space", 1, true) then
			skip_token(parser, "*")
			text = read_raw_argument(parser, "\\" .. name)
		else
			skip_white_space(parser)
			local length_text, next_position = parser.source:match("^([+-]?%d*%.?%d*%s*%a%a)()", parser.position)
			if length_text and next_position then text, parser.position = length_text, next_position end
		end
		local width = text and parse_length(text)
		if not width then
			set_error(parser, "\\" .. name .. "{" .. (text or "") .. "}")
			return create_atom("space", create_element("mrow"), nil, nil)
		end
		if width >= 0 then return create_atom("space", create_space(width), nil, nil) end
		return create_atom("space", create_element("mspace", { style = "margin-left: " .. format_em(width) }), nil, nil)
	end
end

-- Commands that are invisible or have no effect on a single formula.
for _, name in ipairs({ "nonumber", "notag", "relax", "nobreak", "allowbreak", "displaylimits", "hfill", "strut", "mathstrut" }) do
	COMMANDS[name] = function() return create_atom("space", create_element("mrow"), nil, nil) end
end
function COMMANDS.label(parser)
	read_raw_argument(parser, "\\label")
	return create_atom("space", create_element("mrow"), nil, nil)
end
function COMMANDS.tag(parser, parser_style)
	local has_star, children = skip_token(parser, "*"), { create_space(2) }
	if not has_star then children[#children + 1] = create_token("mtext", "(") end
	if skip_token(parser, "{") then parse_text(parser, parser_style, "", nil, children) else set_error(parser, "\\tag") end
	if not has_star then children[#children + 1] = create_token("mtext", ")") end
	return create_atom("space", create_element_with_children("mrow", nil, children), nil, nil)
end

for name, css in pairs(CSS_BY_TEXT_COMMAND) do
	COMMANDS[name] = function(parser, parser_style)
		local children = {}
		--: is(children, List(Element))
		if skip_token(parser, "{") then parse_text(parser, parser_style, css, nil, children) else children[1] = create_token("mtext", read_raw_argument(parser, "\\" .. name), css ~= "" and { style = css } or nil) end
		return create_atom("ord", create_row(children), nil, nil)
	end
end
for name, variant in pairs(VARIANT_BY_TEXT_COMMAND) do
	COMMANDS[name] = function(parser, parser_style)
		local children = {}
		--: is(children, List(Element))
		if skip_token(parser, "{") then parse_text(parser, parser_style, "", variant, children) else set_error(parser, "\\" .. name) end
		return create_atom("ord", create_row(children), nil, nil)
	end
end

for name, variant in pairs({ mathrm = "normal", mathup = "normal", mathbf = "bold", mathit = "italic", boldsymbol = "bold-italic", bm = "bold-italic", pmb = "bold-italic", mathbfit = "bold-italic", mathbb = "double-struck",
	Bbb = "double-struck", mathcal = "script", mathscr = "script", mathfrak = "fraktur", frak = "fraktur", mathsf = "sans-serif", mathtt = "monospace", mathnormal = "" }) do
	COMMANDS[name] = function(parser, parser_style)
		local atom = parse_argument_atom(parser, with_variant(parser_style, variant ~= "" and variant or nil), "\\" .. name)
		if name == "boldsymbol" or name == "bm" or name == "pmb" then return atom end
		return create_atom("ord", atom.node, nil, nil)
	end
end

function COMMANDS.operatorname(parser)
	local has_limits = skip_token(parser, "*")
	local text = read_raw_argument(parser, "\\operatorname")
	text = text:gsub("\\[,:; ]", "\226\128\137"):gsub("\\!", ""):gsub("%s+", ""):gsub("\\mathrm{([^{}]*)}", "%1"):gsub("\\text{([^{}]*)}", "%1"):gsub("[{}]", "")
	local unsupported_command = text:match("\\%a+") or text:match("\\.")
	if unsupported_command then set_error(parser, unsupported_command) end
	if not has_limits then return create_atom("op", create_token("mi", text, #utf8.decode_lossy(text) == 1 and { mathvariant = "normal" } or nil), nil, nil) end
	local atom = create_operator_atom(parser, "op", text, nil)
	atom.limits = "movable"
	return atom
end

for name, class in pairs({ mathop = "op", mathbin = "bin", mathrel = "rel", mathord = "ord", mathopen = "open", mathclose = "close", mathpunct = "punct", mathinner = "inner" }) do
	COMMANDS[name] = function(parser, parser_style)
		local atom = parse_argument_atom(parser, parser_style, "\\" .. name)
		return create_atom(class, atom.node, atom.core_operator, class == "op" and "movable" or nil)
	end
end

-- accent_text: has to be in the operator dictionary of MathML.
local function add_accent_command(name, accent_text, is_stretchy, is_below)
	--: is(name, String); is(accent_text, String); is(is_stretchy, Boolean); is(is_below, Boolean)
	--: returns()
	COMMANDS[name] = function(parser, parser_style)
		local base = parse_argument(parser, parser_style, "\\" .. name)
		local mark = is_stretchy and create_stretchy_atom(parser, "ord", accent_text, nil) or create_operator_atom(parser, "ord", accent_text, nil)
		-- Scripts of a brace go above or below it.
		local is_brace = name:find("brac", 1, true) ~= nil
		return create_atom(is_brace and "op" or "ord", create_element_with_children(is_below and "munder" or "mover", { [is_below and "accentunder" or "accent"] = "true" }, { base, mark.node }), nil, is_brace and "always" or nil)
	end
end
for name, text in ("hat ^ check ˇ tilde ~ acute ´ grave ` breve ˘ bar ¯ vec → dot ˙ ddot ¨ dddot ⃛ mathring ˚"):gmatch("(%S+) (%S+)") do add_accent_command(name, text, false, false) end
for name, text in ("widehat ̂ widecheck ˇ widetilde ~ overline ‾ overbrace ⏞ overbracket ⎴ overparen ⏜ overrightarrow → overleftarrow ← overleftrightarrow ↔"):gmatch("(%S+) (%S+)") do add_accent_command(name, text, true, false) end
for name, text in ("underline _ underbar _ underbrace ⏟ underbracket ⎵ underparen ⏝ underrightarrow → underleftarrow ← underleftrightarrow ↔ utilde ~"):gmatch("(%S+) (%S+)") do add_accent_command(name, text, true, true) end

for name, text in ("xrightarrow → xleftarrow ← xleftrightarrow ↔ xRightarrow ⇒ xLeftarrow ⇐ xLeftrightarrow ⇔ xmapsto ↦ xhookrightarrow ↪ xhookleftarrow ↩ xrightharpoonup ⇀ xleftharpoonup ↼ xrightleftharpoons ⇌ " ..
	"xtwoheadrightarrow ↠ xlongequal ="):gmatch("(%S+) (%S+)") do
	COMMANDS[name] = function(parser, parser_style)
		local script_style, underscript = get_script_style(parser_style), nil
		--: is(underscript, Optional(Element))
		if skip_token(parser, "[") then
			underscript = create_row(add_spaces(parser, script_style, parse_atoms_until(parser, script_style, "]"), nil))
			if not skip_token(parser, "]") then set_error(parser, "\\" .. name .. "[ without ]") end
		end
		local atom = create_stretchy_atom(parser, "rel", text, nil)
		local function add_padding(node)
			--: is(node, Element)
			--: returns(Element)
			return create_element_with_children("mrow", nil, { create_space(0.4), node, create_space(0.4) })
		end
		local overscript = add_padding(parse_argument(parser, script_style, "\\" .. name))
		local node = underscript and create_element_with_children("munderover", nil, { atom.node, add_padding(underscript), overscript }) or create_element_with_children("mover", nil, { atom.node, overscript })
		return create_atom("rel", node, atom.core_operator, nil)
	end
end

for name, element_name in pairs({ overset = "mover", stackrel = "mover", underset = "munder" }) do
	COMMANDS[name] = function(parser, parser_style)
		local command_name = "\\" .. name
		local script = parse_argument(parser, get_script_style(parser_style), command_name)
		local atom = parse_argument_atom(parser, parser_style, command_name)
		return create_atom(name == "stackrel" and "rel" or atom.atom_class, create_element_with_children(element_name, nil, { atom.node, script }), atom.core_operator, nil)
	end
end

function COMMANDS.substack(parser, parser_style)
	if not skip_token(parser, "{") then set_error(parser, "\\substack") end
	local element = parse_table(parser, { parser_style = parser_style, attributes = {}, get_column = function() return { css = "padding: 0", preceding_class = nil } end }, "}")
	if not skip_token(parser, "}") then set_error(parser, "a { without }") end
	return create_atom("ord", element, nil, nil)
end

function COMMANDS.phantom(parser, parser_style) return create_atom("ord", create_element_with_children("mphantom", nil, { parse_argument(parser, parser_style, "\\phantom") }), nil, nil) end
function COMMANDS.hphantom(parser, parser_style) return create_atom("ord", create_element_with_children("mpadded", { height = "0", depth = "0" }, { create_element_with_children("mphantom", nil, { parse_argument(parser, parser_style, "\\hphantom") }) }), nil, nil) end
function COMMANDS.vphantom(parser, parser_style) return create_atom("ord", create_element_with_children("mpadded", { width = "0" }, { create_element_with_children("mphantom", nil, { parse_argument(parser, parser_style, "\\vphantom") }) }), nil, nil) end
function COMMANDS.smash(parser, parser_style)
	read_optional_argument(parser)
	return create_atom("ord", create_element_with_children("mpadded", { height = "0", depth = "0" }, { parse_argument(parser, parser_style, "\\smash") }), nil, nil)
end
for _, name in ipairs({ "mathrlap", "rlap" }) do
	COMMANDS[name] = function(parser, parser_style) return create_atom("ord", create_element_with_children("mpadded", { width = "0" }, { parse_argument(parser, parser_style, "\\" .. name) }), nil, nil) end
end
-- MathML Core has borders only for tables, so this is a table with one cell.
function COMMANDS.boxed(parser, parser_style)
	local cell = create_element_with_children("mtd", { style = "border: 0.05em solid; padding: 0.3em 0.3em" }, { parse_argument(parser, with_math_style(parser_style, 0), "\\boxed") })
	return create_atom("ord", create_element_with_children("mtable", { displaystyle = "true" }, { create_element_with_children("mtr", nil, { cell }) }), nil, nil)
end

local NEGATED_SYMBOLS = { ["="] = "≠", ["∈"] = "∉", ["∋"] = "∌", ["≡"] = "≢", ["∼"] = "≁", ["≃"] = "≄", ["≅"] = "≇", ["≈"] = "≉", ["<"] = "≮", [">"] = "≯", ["≤"] = "≰", ["≥"] = "≱", ["⊂"] = "⊄", ["⊃"] = "⊅", ["⊆"] = "⊈", ["⊇"] = "⊉",
	["∣"] = "∤", ["|"] = "∤", ["∥"] = "∦", ["∃"] = "∄", ["→"] = "↛", ["←"] = "↚", ["⇒"] = "⇏", ["⇐"] = "⇍", ["⇔"] = "⇎", ["↔"] = "↮", ["⊢"] = "⊬", ["⊨"] = "⊭", ["≺"] = "⊀", ["≻"] = "⊁" }
--: is(NEGATED_SYMBOLS, Map(String, String))
COMMANDS["not"] = function(parser, parser_style)
	local atom = parse_argument_atom(parser, parser_style, "\\not")
	local text_node = atom.node.child_nodes[1]
	if text_node and text_node.discriminator == "text" then text_node.text = NEGATED_SYMBOLS[text_node.text] or text_node.text .. "\204\184" else set_error(parser, "\\not") end
	return atom
end

for _, name in ipairs({ "pmod", "mod", "pod" }) do
	COMMANDS[name] = function(parser, parser_style)
		local children = { create_space(parser_style.math_style == 0 and 1 or 4 / 9) }
		if name ~= "mod" then children[#children + 1] = create_operator_atom(parser, "open", "(", "prefix").node end
		if name ~= "pod" then
			children[#children + 1] = create_token("mi", "mod")
			children[#children + 1] = create_space(1 / 3)
		end
		children[#children + 1] = parse_argument(parser, parser_style, "\\" .. name)
		if name ~= "mod" then children[#children + 1] = create_operator_atom(parser, "close", ")", "postfix").node end
		return create_atom("ord", create_element_with_children("mrow", nil, children), nil, nil)
	end
end

-- As in amsmath, the dots are centered before a binary operator or relation.
function COMMANDS.dots(parser)
	local next_token = peek_token(parser)
	local symbol = next_token and symbols[next_token:match("^\\(.+)$") or ""]
	local symbol_class = symbol and symbol.symbol_class or next_token and CLASS_BY_CHARACTER[next_token]
	return create_atom("inner", create_token("mi", (symbol_class == "bin" or symbol_class == "rel") and "⋯" or "…"), nil, nil)
end

COMMANDS.begin = parse_environment

-- Lists of atoms ------------------------------------------------------------------------------

local MATH_STYLE_BY_COMMAND = { ["\\displaystyle"] = 0, ["\\textstyle"] = 1, ["\\scriptstyle"] = 2, ["\\scriptscriptstyle"] = 3 }
--: is(MATH_STYLE_BY_COMMAND, Map(String, Number))
-- Old commands that apply up to the end of the group.
local VARIANT_BY_OLD_COMMAND = { ["\\rm"] = "normal", ["\\bf"] = "bold", ["\\it"] = "italic", ["\\sf"] = "sans-serif", ["\\tt"] = "monospace", ["\\cal"] = "script" }
--: is(VARIANT_BY_OLD_COMMAND, Map(String, String))
local IS_GROUP_END = { ["}"] = true, ["&"] = true, ["\\\\"] = true, ["\\cr"] = true, ["\\newline"] = true, ["\\end"] = true, ["\\right"] = true, ["\\middle"] = true, ["\\hline"] = true }
--: is(IS_GROUP_END, Set(String))
local IS_INFIX_COMMAND = { ["\\over"] = true, ["\\atop"] = true, ["\\choose"] = true }
--: is(IS_INFIX_COMMAND, Set(String))

-- Parses an atom without its scripts. next_token: its first token, which is already consumed.
local function parse_nucleus(parser, parser_style, next_token)
	--: is(parser, Parser); is(parser_style, ParserStyle); is(next_token, String)
	--: returns(Atom)
	local name = next_token:match("^\\(.+)$")
	if name then
		local command, symbol = COMMANDS[name], symbols[name]
		if command then return command(parser, parser_style) end
		if symbol then return create_symbol_atom(parser, parser_style, symbol.symbol_class, symbol.text) end
		set_error(parser, next_token)
		return create_atom("ord", create_element("mrow"), nil, nil)
	end
	if next_token == "{" then
		local atoms = parse_atoms_until(parser, parser_style, "}")
		if not skip_token(parser, "}") then set_error(parser, "a { without }") end
		return create_atom("ord", create_row(add_spaces(parser, parser_style, atoms, nil)), nil, nil)
	end
	if next_token == "~" then return create_atom("space", create_space(1 / 3), nil, nil) end
	if next_token == "$" or next_token == "#" then set_error(parser, next_token) end
	if next_token:find("^%d$") then
		-- A number is one <mn>. In TeX, scripts belong only to its last digit, which looks the same.
		local rest, next_position = parser.source:match("^([%d.]*%d)()", parser.position)
		if rest and next_position then next_token, parser.position = next_token .. rest, next_position end
		return create_atom("ord", create_letter_token("mn", next_token, parser_style.variant), nil, nil)
	end
	if parser_style.variant and parser_style.variant ~= "bold-italic" and next_token:find("^%a$") then
		-- A word is one <mi>, but a last letter with scripts gets its own.
		local rest, next_position = parser.source:match("^(%a+)()", parser.position)
		if rest and next_position then
			if parser.source:find("^%s*[%^_']", next_position) then rest, next_position = rest:sub(1, -2), next_position - 1 end
			next_token, parser.position = next_token .. rest, next_position
		end
		return create_atom("ord", create_letter_token("mi", next_token, parser_style.variant), nil, nil)
	end
	return create_character_atom(parser, parser_style, next_token)
end

local function read_atoms(parser, parser_style, closing_token)
	--: is(parser, Parser); is(parser_style, ParserStyle); is(closing_token, Optional(String))
	--: returns(List(Atom))
	local atoms = {}
	--: is(atoms, List(Atom))
	parser.nesting_depth = parser.nesting_depth + 1
	if parser.nesting_depth > MAX_NESTING_DEPTH then set_error(parser, ("more than %d nested groups"):format(MAX_NESTING_DEPTH)) end
	while true do
		local next_token, next_position = peek_token(parser)
		if not next_token or next_token == closing_token or IS_GROUP_END[next_token] then break end
		parser.position = next_position
		local math_style, variant = MATH_STYLE_BY_COMMAND[next_token], VARIANT_BY_OLD_COMMAND[next_token]
		if math_style then
			local inner_style = with_math_style(parser_style, math_style)
			atoms[#atoms + 1] = create_atom("ord", create_styled_element(math_style, add_spaces(parser, inner_style, parse_atoms_until(parser, inner_style, closing_token or "}"), nil)), nil, nil)
		elseif variant then
			for _, atom in ipairs(parse_atoms_until(parser, with_variant(parser_style, variant), closing_token or "}")) do atoms[#atoms + 1] = atom end
		elseif IS_INFIX_COMMAND[next_token] then
			local fraction_style = with_math_style(parser_style, parser_style.math_style + 1)
			local numerator = create_row(add_spaces(parser, fraction_style, atoms, nil))
			local node = create_element_with_children("mfrac", next_token ~= "\\over" and { linethickness = "0" } or nil, { numerator, create_row(add_spaces(parser, fraction_style, parse_atoms_until(parser, fraction_style, closing_token or "}"), nil)) })
			atoms = { create_atom("ord", next_token == "\\choose" and add_delimiters(parser, "(", node, ")") or node, nil, nil) }
		elseif next_token == "^" or next_token == "_" or next_token == "'" then
			-- Scripts without a base.
			parser.position = next_position - #next_token
			atoms[#atoms + 1] = parse_scripts(parser, parser_style, create_atom("ord", create_element("mrow"), nil, nil))
		else
			local atom = parse_nucleus(parser, parser_style, next_token)
			atoms[#atoms + 1] = closing_token and atom.atom_class ~= "space" and parse_scripts(parser, parser_style, atom) or atom
		end
		if not closing_token then break end
	end
	parser.nesting_depth = parser.nesting_depth - 1
	return atoms
end

-- Adds attributes to the operators that need other properties than those in the dictionary.
local function set_operator_attributes(parser, root)
	--: is(parser, Parser); is(root, Element)
	--: returns()
	for _, operator_element in ipairs(dom_tree.list_descendant_elements_by_name(root, "mo")) do
		local spacing, text, parent = parser.spacing_by_operator[operator_element], dom_tree.get_text_content(operator_element), operator_element.parent
		if spacing and parent then
			local sibling_count = #parent.child_nodes
			local form = sibling_count > 1 and (operator_element.child_index == 1 and "prefix" or operator_element.child_index == sibling_count and "postfix") or "infix"
			local dictionary_properties = operators.get_properties(text, form, false)
			local attributes, requested_form = operator_element.attributes, spacing.form
			if requested_form then
				local requested_properties = operators.get_properties(text, requested_form, true)
				if requested_properties ~= dictionary_properties then
					attributes.form = requested_form
					dictionary_properties = requested_properties
				end
			end
			if spacing.left_space ~= dictionary_properties.left_space then attributes.lspace = spacing.left_space == 0 and "0" or format_em(spacing.left_space / 18) end
			if spacing.right_space ~= dictionary_properties.right_space then attributes.rspace = spacing.right_space == 0 and "0" or format_em(spacing.right_space / 18) end
			if spacing.is_stretchy ~= dictionary_properties.is_stretchy then attributes.stretchy = tostring(spacing.is_stretchy) end
			if spacing.is_stretchy and not dictionary_properties.is_symmetric and not operators.is_horizontally_stretchy(utf8.decode_lossy(text)[1] or 0) then attributes.symmetric = "true" end
			local has_limits = parent.name == "munder" or parent.name == "mover" or parent.name == "munderover"
			if spacing.has_movable_limits ~= dictionary_properties.has_movable_limits and (has_limits or spacing.has_movable_limits) then attributes.movablelimits = tostring(spacing.has_movable_limits) end
		end
	end
end

-- Returns a <math> element, or nil and an error message or the first unsupported command, such as "\\foo".
-- is_display: whether the formula has a line of its own.
function M.parse_tex(source, is_display)
	--: is(source, String); is(is_display, Boolean)
	--: returns(Optional(Element), Optional(String))
	local parser = { source = source, position = 1, nesting_depth = 0, spacing_by_operator = {}, error_message = nil, parse_atoms = read_atoms }
	--: is(parser, Parser)
	local parser_style = { math_style = is_display and 0 or 1, variant = nil }
	--: is(parser_style, ParserStyle)
	local atoms = parse_atoms_until(parser, parser_style, "")
	local remaining_token = peek_token(parser)
	-- KaTeX also allows rows without an environment.
	if remaining_token == "\\\\" or remaining_token == "\\newline" then
		parser.position = 1
		local element = parse_table(parser, { parser_style = parser_style, attributes = is_display and { displaystyle = "true" } or {}, get_column = get_only_column }, "")
		atoms, remaining_token = { create_atom("ord", element, nil, nil) }, peek_token(parser)
	end
	if remaining_token then set_error(parser, remaining_token == "}" and "a } without {" or remaining_token) end
	local error_message = parser.error_message
	if error_message then return nil, error_message end
	-- The annotation is for copying and for screen readers.
	local semantics = create_element_with_children("semantics", nil, { create_element_with_children("mrow", nil, add_spaces(parser, parser_style, atoms, nil)), create_token("annotation", source, { encoding = "application/x-tex" }) })
	local root = create_element_with_children("math", is_display and { display = "block" } or nil, { semantics })
	set_operator_attributes(parser, root)
	return root
end

return M
