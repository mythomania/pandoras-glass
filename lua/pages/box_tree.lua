-- What the elements of a page become when it's laid out (CSS 2.2, 9.2; CSS Display 3; CSS Tables 3, 2): blocks, lines, tables, and what
-- stands for itself, such as a picture.
--
--   boxes.of(page, styling, options) -> Tree. tree.root: the box of <html>. tree.texts: every box of lines in the order of the text, each
--   one's number its place in this list boxes.number(value, bullet) -> how a list writes a number, without what comes after it, or nil if
--   it can't
local inline = require("pages.inline_formatting")
local properties = require("pages.properties")
local styles = require("pages.styles")
local tree = require("pages.dom_tree")
local utf8 = require("unicode.utf8")
local values = require("pages.css_values")

local M = {}

local floor = math.floor

--: local Element = tree.Element
--: local Style = properties.Style

-- What stands before a list item. symbol: "disc", "circle", "square", "open" or "closed", or "" for text.
--: Marker = { text = String, symbol = String, style = Style }
-- Something that isn't made of text. label: what to say if it can't be shown.
--: Replaced = { discriminator = "replaced", kind = OneOf("picture", "formula", "check", "nothing"), element = Element, label = String }
--: Blocks = { discriminator = "blocks", all = List(Box) }
-- number: in tree.texts. pieces: atoms are boxes yet.
--: Lines = { discriminator = "lines", pieces = List(Piece), number = Number }
--: Cell = { box = Box, columns = Number, rows = Number }
--: Row = { style = Style, element = Optional(Element), cells = List(Cell) }
--: Group = { style = Style, element = Optional(Element), rows = List(Row), what = OneOf("table-header-group", "table-row-group", "table-footer-group") }
--: Column = { style = Style, span = Number, group = Optional(Style) }
--: Table = { discriminator = "table", captions = List(Box), columns = List(Column), groups = List(Group) }
-- element: whose box it is, nil if it's made only to hold others. style: with is_own false that of what is around it, of which only what is
-- passed on counts.
--: Box = { style = Style, element = Optional(Element), is_own = Boolean, what = OneOf(Blocks, Lines, Table, Replaced), marker = Optional(Marker) }
--: AtomPiece = { discriminator = "atom", style = Style, element = Optional(Element), box = Box }
--: Piece = OneOf(inline.TextPiece, inline.OpenPiece, inline.ClosePiece, inline.BreakPiece, AtomPiece)
--: Text = { box = Box, lines = Lines }
--: Tree = { root = Box, texts = List(Text) }
-- is_open: whether <details> shows what's in it. nil: as its attribute says.
--: Options = { is_open = Optional(Function({ Element }, { Boolean })) }

-- Numbers of lists ------------------------------------------------------------------------------------------------------------

local ROMAN = { { 1000, "m" }, { 900, "cm" }, { 500, "d" }, { 400, "cd" }, { 100, "c" }, { 90, "xc" }, { 50, "l" }, { 40, "xl" }, { 10, "x" }, { 9, "ix" }, { 5, "v" }, { 4, "iv" }, { 1, "i" } }
--: RomanPart = { Number, String }
--: is(ROMAN, List(RomanPart))
local GREEK = "αβγδεζηθικλμνξοπρστυφχψω"

local function letters(value, count, letter)
	--: is(value, Number); is(count, Number); is(letter, Function({ Number }, { String }))
	--: returns(String)
	local out = ""
	while value > 0 do
		out = letter((value - 1) % count) .. out
		value = floor((value - 1) / count)
	end
	return out
end

-- CSS Counter Styles 3, 6: what a kind of numbers doesn't reach is written with digits.
function M.number(value, bullet)
	--: is(value, Number); is(bullet, String)
	--: returns(String)
	local digits = ("%d"):format(value)
	if bullet == "decimal-leading-zero" then return math.abs(value) < 10 and (value < 0 and "-0" or "0") .. math.abs(value) or digits end
	if value > 0 then
		if bullet == "lower-alpha" or bullet == "lower-latin" then return letters(value, 26, function(i) return string.char(97 + i) end) end
		if bullet == "upper-alpha" or bullet == "upper-latin" then return letters(value, 26, function(i) return string.char(65 + i) end) end
		if bullet == "lower-greek" then return letters(value, 24, function(i) return GREEK:sub(i * 2 + 1, i * 2 + 2) end) end
		if (bullet == "lower-roman" or bullet == "upper-roman") and value < 4000 then
			local out = ""
			for _, part in ipairs(ROMAN) do
				while value >= part[1] do out, value = out .. part[2], value - part[1] end
			end
			return bullet == "upper-roman" and out:upper() or out
		end
	end
	return digits
end

local SYMBOLS = { disc = "disc", circle = "circle", square = "square", ["disclosure-open"] = "open", ["disclosure-closed"] = "closed" }
--: is(SYMBOLS, Map(String, String))

-- Quotes for `quotes: auto`, by language (CLDR). Others have those of English.
local QUOTES = { de = "„“‚‘", fr = "««»»", es = "«»“”", it = "«»“”", pl = "„”«»", ru = "«»„“", uk = "«»„“", cs = "„“‚‘", sv = "””’’", fi = "””’’", da = "“”‘’", nl = "‘’“”", pt = "“”‘’", ja = "「」『』", zh = "“”‘’", hu = "„”»«" }
--: is(QUOTES, Map(String, String))
local function quotes_of(language)
	--: is(language, Optional(String))
	--: returns(List(String))
	local out = {}
	--: is(out, List(String))
	local all = QUOTES[language and language:lower():match("^%a+") or ""] or "“”‘’"
	if language and language:lower():match("^fr") then all = "«»«»" end
	for _, cp in ipairs((utf8.decode_lossy(all))) do out[#out + 1] = utf8.encode_code_point(cp) end
	return out
end

-- The tree --------------------------------------------------------------------------------------------------------------------

local INLINE = { inline = true, ["inline-block"] = true, ["inline-table"] = true }
--: is(INLINE, Set(String))
local GROUPS = { ["table-header-group"] = true, ["table-row-group"] = true, ["table-footer-group"] = true }
--: is(GROUPS, Set(String))
local LISTS = { ol = true, ul = true, menu = true, dir = true }
--: is(LISTS, Set(String))

function M.language(element)
	--: is(element, Optional(Element))
	--: returns(Optional(String))
	local at = element
	while at do
		local own = at.attributes.lang or at.attributes["xml:lang"]
		if own then return own ~= "" and own or nil end
		at = at.parent
	end
	return nil
end

local function count_of(text, most)
	--: is(text, Optional(String)); is(most, Number)
	--: returns(Number)
	local digits = text and text:match("^%s*%+?(%d+)")
	local value = type(digits) == "string" and tonumber(digits) or 1
	return math.min(most, math.max(1, value))
end

function M.create(page, styling, options)
	--: is(page, tree.Page); is(styling, styles.Styling); is(options, Options)
	--: returns(Tree)
	local texts, quote_depth = {}, 0
	--: is(texts, List(Text))
	local counts = {}
	--: is(counts, Map(Element, Number))

	-- What an anonymous box looks like: only what is passed on.
	local plains = weak_map()
	--: is(plains, Map(Style, Style))
	local function plain(style, display)
		--: is(style, Style); is(display, properties.Display)
		--: returns(Style)
		local own = plains[style]
		if not own or own.display ~= display then
			own = properties.create_inherited_style(style)
			own.display, own.text_decorations, own.unicode_bidi = display, style.text_decorations, style.unicode_bidi == "plaintext" and "plaintext" or "normal"
			plains[style] = own
		end
		return own
	end

	local function number_of(element)
		--: is(element, Element)
		--: returns(Number)
		local owner = element.parent
		while owner and not LISTS[owner.name] do owner = owner.parent end
		owner = owner or element.parent or element
		local own = tonumber(element.attributes.value or "")
		local step = owner.name == "ol" and owner.attributes.reversed and -1 or 1
		local value = counts[owner]
		if own and element.name == "li" then value = floor(own)
		elseif value then value = value + step
		else
			local start = owner.name == "ol" and tonumber(owner.attributes.start or "") or nil
			if start then value = floor(start)
			elseif step < 0 then
				value = 0
				for _, one in ipairs(tree.list_descendant_elements_by_name(owner, "li")) do
					local around = one.parent
					while around and not LISTS[around.name] do around = around.parent end
					if around == owner and styling.get_computed_style(one).style.display == "list-item" then value = value + 1 end
				end
			else value = 1 end
		end
		counts[owner] = value
		return value
	end

	local function marker_of(element, style)
		--: is(element, Element); is(style, Style)
		--: returns(Optional(Marker))
		local value = number_of(element)
		if style.list_style_type == "none" then return nil end
		local own = properties.create_inherited_style(style)
		own.white_space, own.text_transform, own.text_indent, own.unicode_bidi = "pre", "none", { px = 0, percentage = 0 }, "isolate"
		if style.list_style_type == "text" then return { text = style.list_style_text, symbol = "", style = own } end
		local symbol = SYMBOLS[style.list_style_type]
		if symbol then return { text = "", symbol = symbol, style = own } end
		return { text = M.number(value, style.list_style_type) .. ". ", symbol = "", style = own }
	end

	-- Gathers what comes one after another in a box, and puts lines around what stands in lines.
	--: Gathered = { all = List(Box), pieces = List(Piece), open = List(inline.OpenPiece), has_blocks = Boolean, style = Style, is_blank = Boolean, parts = Optional(List(Part)) }
	-- A part of a table that stands outside of one, or what stands in a table without being a part.
	--: Part = { what = String, style = Style, element = Optional(Element), box = Optional(Box) }

	local function gathering(style)
		--: is(style, Style)
		--: returns(Gathered)
		return { all = {}, pieces = {}, open = {}, has_blocks = false, style = style, is_blank = true, parts = nil }
	end

	local function has_edges(style)
		--: is(style, Style)
		--: returns(Boolean)
		local function is_there(length)
			--: is(length, Optional(values.Length))
			--: returns(Boolean)
			return length ~= nil and (length.px ~= 0 or length.percentage ~= 0)
		end
		return is_there(style.margin_left) or is_there(style.margin_right) or is_there(style.padding_left) or is_there(style.padding_right) or style.border_left.style ~= "none" and style.border_left.width > 0
			or style.border_right.style ~= "none" and style.border_right.width > 0
	end

	local function lines_box(style, pieces)
		--: is(style, Style); is(pieces, List(Piece))
		--: returns(Box, Lines)
		local lines = { discriminator = "lines", pieces = pieces, number = 0 }
		--: is(lines, Lines)
		local box = { style = style, element = nil, is_own = false, what = lines, marker = nil }
		--: is(box, Box)
		return box, lines
	end

	-- What stood in lines until now ends before a block.
	local function end_lines(into)
		--: is(into, Gathered)
		--: returns()
		local pieces = into.pieces
		for _ = 1, #into.open do pieces[#pieces + 1] = { discriminator = "close", is_end = false } end
		if not into.is_blank then
			local style = plain(into.style, "block")
			-- CSS 2.2, 16.1: of the lines that stand between blocks, only those at the very beginning are indented.
			if #into.all > 0 and (style.text_indent.px ~= 0 or style.text_indent.percentage ~= 0) then
				style = properties.create_inherited_style(style)
				style.display, style.text_decorations, style.unicode_bidi, style.text_indent = "block", into.style.text_decorations, into.style.unicode_bidi == "plaintext" and "plaintext" or "normal", { px = 0, percentage = 0 }
			end
			into.all[#into.all + 1] = (lines_box(style, pieces))
		end
		into.pieces, into.is_blank = {}, true
		for i, one in ipairs(into.open) do
			local again = { discriminator = "open", style = one.style, element = one.element, is_start = false }
			--: is(again, inline.OpenPiece)
			into.open[i], into.pieces[i] = again, again
		end
	end
	local make_table_around

	-- Parts of a table that stand without one get one around them.
	local function end_parts(into)
		--: is(into, Gathered)
		--: returns()
		local parts = into.parts
		into.parts = nil
		if not parts then return end
		local box = make_table_around(plain(into.style, "table"), nil, parts)
		end_lines(into)
		into.all[#into.all + 1], into.has_blocks = box, true
	end
	local function add_block(into, box)
		--: is(into, Gathered); is(box, Box)
		--: returns()
		end_parts(into)
		end_lines(into)
		into.all[#into.all + 1], into.has_blocks = box, true
	end
	local function add_text(into, text, style, element, is_opaque)
		--: is(is_opaque, Optional(Boolean)); is(into, Gathered); is(text, String); is(style, Style); is(element, Optional(Element))
		--: returns()
		if text == "" then return end
		local is_blank = not text:find("[^ \t\r\n\f]") and (style.white_space == "normal" or style.white_space == "nowrap" or style.white_space == "pre-line" and not text:find("\n", 1, true))
		if into.parts then
			if is_blank then return end
			end_parts(into)
		end
		if not is_blank then into.is_blank = false end
		into.pieces[#into.pieces + 1] = { discriminator = "text", text = text, style = style, element = element, is_opaque = is_opaque or false }
	end
	local function add_piece(into, piece)
		--: is(into, Gathered); is(piece, Piece)
		--: returns()
		end_parts(into)
		into.pieces[#into.pieces + 1], into.is_blank = piece, false
	end

	-- The boxes of what has been gathered, for a box of this style.
	local function finished(into, style, element)
		--: is(into, Gathered); is(style, Style); is(element, Optional(Element))
		--: returns(Box)
		end_parts(into)
		if not into.has_blocks then
			local pieces = into.pieces
			if into.is_blank then
				local none = { discriminator = "blocks", all = {} }
				--: is(none, Blocks)
				return { style = style, element = element, is_own = true, what = none, marker = nil }
			end
			local lines = { discriminator = "lines", pieces = pieces, number = 0 }
			--: is(lines, Lines)
			return { style = style, element = element, is_own = true, what = lines, marker = nil }
		end
		end_lines(into)
		local blocks = { discriminator = "blocks", all = into.all }
		--: is(blocks, Blocks)
		return { style = style, element = element, is_own = true, what = blocks, marker = nil }
	end

	local add_nodes, add_element, table_of

	local function generated(into, element, which)
		--: is(into, Gathered); is(element, Element); is(which, OneOf("before", "after"))
		--: returns()
		local own = styling.get_pseudo_element_style(element, which)
		if not own or own.style.display == "none" then return end
		local style = own.style
		local text = ""
		for _, piece in ipairs(style.content_items or {}) do
			if piece.discriminator == "text" then text = text .. piece.text
			else
				local all = style.quotes or quotes_of(M.language(element))
				if piece.discriminator == "close-quote" and quote_depth > 0 then quote_depth = quote_depth - 1 end
				local at = math.min(quote_depth, #all / 2 - 1)
				if at >= 0 then text = text .. (all[at * 2 + (piece.discriminator == "open-quote" and 1 or 2)] or "") end
				if piece.discriminator == "open-quote" then quote_depth = quote_depth + 1 end
			end
		end
		if style.display == "inline" or style.display == "contents" then
			if style.display == "inline" then
				end_parts(into)
				if has_edges(style) then into.is_blank = false end
				into.pieces[#into.pieces + 1] = { discriminator = "open", style = style, element = nil, is_start = true }
			end
			add_text(into, text, style, nil)
			if style.display == "inline" then into.pieces[#into.pieces + 1] = { discriminator = "close", is_end = true } end
			return
		end
		local inner = gathering(style)
		add_text(inner, text, style, nil)
		local box = finished(inner, style, nil)
		if INLINE[style.display] then add_piece(into, { discriminator = "atom", style = style, element = nil, box = box }) else add_block(into, box) end
	end

	-- All that is in an element, with what comes before and after it.
	local function add_inside(into, element, style)
		--: is(into, Gathered); is(element, Element); is(style, Style)
		--: returns()
		generated(into, element, "before")
		add_nodes(into, element, style)
		generated(into, element, "after")
	end

	local function box_of(element, style)
		--: is(element, Element); is(style, Style)
		--: returns(Box)
		if style.display == "table" or style.display == "inline-table" then return table_of(element, style) end
		local into = gathering(style)
		local marker = style.display == "list-item" and marker_of(element, style) or nil
		if marker and style.is_marker_inside then
			if marker.symbol == "" then
				into.pieces[1] = { discriminator = "open", style = marker.style, element = nil, is_start = true }
				add_text(into, marker.text, marker.style, nil)
				into.pieces[#into.pieces + 1] = { discriminator = "close", is_end = true }
			else
				local nothing = { discriminator = "replaced", kind = "nothing", element = element, label = "" }
				--: is(nothing, Replaced)
				local box = { style = marker.style, element = nil, is_own = false, what = nothing, marker = marker }
				--: is(box, Box)
				add_piece(into, { discriminator = "atom", style = marker.style, element = nil, box = box })
			end
			marker = nil
		end
		add_inside(into, element, style)
		local box = finished(into, style, element)
		box.marker = marker
		return box
	end

	local function replaced(element, style)
		--: is(element, Element); is(style, Style)
		--: returns(Optional(Box))
		local name, own = element.name, element.attributes
		local kind, label = nil, ""
		--: is(kind, Optional(OneOf("picture", "formula", "check", "nothing")))
		if element.element_namespace == "math" then kind = "formula"
		elseif element.element_namespace == "svg" then kind = "nothing"
		elseif name == "img" then kind, label = "picture", own.alt or ""
		elseif name == "input" and (own.type or ""):lower() == "checkbox" or name == "input" and (own.type or ""):lower() == "radio" then kind = "check"
		elseif name == "input" and (own.type or ""):lower() == "image" then kind, label = "picture", own.alt or ""
		elseif name == "video" or name == "iframe" or name == "embed" or name == "audio" then kind, label = "nothing", own.title or own["aria-label"] or "" end
		if not kind then return nil end
		local what = { discriminator = "replaced", kind = kind, element = element, label = label }
		--: is(what, Replaced)
		return { style = style, element = element, is_own = true, what = what, marker = nil }
	end

	function add_element(into, element)
		--: is(into, Gathered); is(element, Element)
		--: returns()
		local style = styling.get_computed_style(element).style
		local display = style.display
		if display == "none" then return end
		if element.element_namespace == "html" then
			if element.name == "br" then
				end_parts(into)
				into.pieces[#into.pieces + 1], into.is_blank = { discriminator = "break", element = element }, false
				return
			elseif element.name == "wbr" then
				add_text(into, "\226\128\139", style, element, true)
				return
			end
		end
		local as_one = replaced(element, style)
		if as_one then
			local is_block = display == "block" or display == "list-item" or display == "flow-root" or display == "table" or element.name == "math" and element.attributes.display == "block"
			if is_block then add_block(into, as_one) else add_piece(into, { discriminator = "atom", style = style, element = element, box = as_one }) end
			return
		end
		if display == "contents" then add_inside(into, element, style)
		elseif display == "inline" then
			end_parts(into)
			local open = { discriminator = "open", style = style, element = element, is_start = true }
			--: is(open, inline.OpenPiece)
			if has_edges(style) then into.is_blank = false end
			into.pieces[#into.pieces + 1], into.open[#into.open + 1] = open, open
			if element.name == "input" then add_text(into, element.attributes.value or element.attributes.placeholder or "", style, element) end
			add_inside(into, element, style)
			end_parts(into)
			into.open[#into.open] = nil
			into.pieces[#into.pieces + 1] = { discriminator = "close", is_end = true }
		elseif INLINE[display] then
			if element.name == "input" then
				local inner = gathering(style)
				add_text(inner, element.attributes.value or element.attributes.placeholder or "", style, element)
				add_piece(into, { discriminator = "atom", style = style, element = element, box = finished(inner, style, element) })
			else add_piece(into, { discriminator = "atom", style = style, element = element, box = box_of(element, style) }) end
		elseif GROUPS[display] or display == "table-row" or display == "table-cell" or display == "table-caption" or display == "table-column" or display == "table-column-group" then
			local parts = into.parts or {}
			--: is(parts, List(Part))
			parts[#parts + 1] = { what = display, style = style, element = element, box = nil }
			into.parts = parts
		else add_block(into, box_of(element, style)) end
	end

	function add_nodes(into, element, style)
		--: is(into, Gathered); is(element, Element); is(style, Style)
		--: returns()
		local closed, summary = false, nil
		--: is(summary, Optional(Element))
		if element.name == "details" and element.element_namespace == "html" then
			local is_open = options.is_open
			if is_open then closed = not is_open(element) else closed = element.attributes.open == nil end
			for _, node in ipairs(element.child_nodes) do
				if node.discriminator == "element" and node.name == "summary" then summary = summary or node else end
			end
			if summary then add_element(into, summary) end
			if closed then return end
		end
		for _, node in ipairs(element.child_nodes) do
			if node.discriminator == "text" then add_text(into, node.text, style, element) else if node ~= summary then add_element(into, node) end end
		end
	end

	-- Tables ------------------------------------------------------------------------------------------------------------------

	-- What stands in a part of a table, as parts: what isn't one itself is gathered in boxes.
	local function parts_in(element, style)
		--: is(element, Element); is(style, Style)
		--: returns(List(Part))
		local parts, loose = {}, gathering(plain(style, "block"))
		--: is(parts, List(Part))
		local function end_loose()
			if not loose.is_blank or loose.has_blocks then
				parts[#parts + 1] = { what = "loose", style = loose.style, element = nil, box = finished(loose, plain(style, "table-cell"), nil) }
			end
			loose = gathering(plain(style, "block"))
		end
		local function add(around, own)
			--: is(around, Element); is(own, Style)
			--: returns()
			for _, node in ipairs(around.child_nodes) do
				if node.discriminator == "text" then add_text(loose, node.text, own, around)
				else
					local child = styling.get_computed_style(node).style
					local display = child.display
					if display == "contents" and not replaced(node, child) then add(node, child)
					elseif display:find("^table%-") and not replaced(node, child) then
						end_loose()
						parts[#parts + 1] = { what = display, style = child, element = node, box = nil }
					elseif display ~= "none" then add_element(loose, node) end
				end
			end
		end
		generated(loose, element, "before")
		add(element, style)
		generated(loose, element, "after")
		end_loose()
		return parts
	end

	local function cell_of(part)
		--: is(part, Part)
		--: returns(Cell)
		local element = part.element
		local box = part.box or element and box_of(element, part.style)
		if not box then error("a cell without anything", 0) end
		local own = element and element.attributes or {}
		--: is(own, Map(String, String))
		local rows = own.rowspan
		return { box = box, columns = count_of(own.colspan, 1000), rows = rows and rows:match("^%s*0+%s*$") and 0 or count_of(rows, 65534) }
	end

	local function row_of(style, element, parts)
		--: is(style, Style); is(element, Optional(Element)); is(parts, List(Part))
		--: returns(Row)
		local row = { style = style, element = element, cells = {} }
		--: is(row, Row)
		for _, part in ipairs(parts) do
			if part.what == "table-cell" or part.what == "loose" then row.cells[#row.cells + 1] = cell_of(part)
			else
				-- Another part of a table stands in the row: it gets a cell and a table of its own.
				local box = make_table_around(plain(style, "table"), nil, { part })
				local blocks = { discriminator = "blocks", all = { box } }
				--: is(blocks, Blocks)
				row.cells[#row.cells + 1] = { box = { style = plain(style, "table-cell"), element = nil, is_own = true, what = blocks, marker = nil }, columns = 1, rows = 1 }
			end
		end
		return row
	end

	local function group_of(style, element, parts, what)
		--: is(style, Style); is(element, Optional(Element)); is(parts, List(Part)); is(what, OneOf("table-header-group", "table-row-group", "table-footer-group"))
		--: returns(Group)
		local group = { style = style, element = element, rows = {}, what = what }
		--: is(group, Group)
		local cells = {}
		--: is(cells, List(Part))
		local function end_cells()
			if #cells > 0 then group.rows[#group.rows + 1] = row_of(plain(style, "table-row"), nil, cells) end
			cells = {}
		end
		for _, part in ipairs(parts) do
			local own = part.element
			if part.what == "table-row" and own then
				end_cells()
				group.rows[#group.rows + 1] = row_of(part.style, own, parts_in(own, part.style))
			else cells[#cells + 1] = part end
		end
		end_cells()
		return group
	end

	function make_table_around(style, element, parts)
		--: is(style, Style); is(element, Optional(Element)); is(parts, List(Part))
		--: returns(Box)
		local made = { discriminator = "table", captions = {}, columns = {}, groups = {} }
		--: is(made, Table)
		local rows, has_header, has_footer = {}, false, false
		--: is(rows, List(Part))
		local function end_rows()
			if #rows > 0 then made.groups[#made.groups + 1] = group_of(plain(style, "table-row-group"), nil, rows, "table-row-group") end
			rows = {}
		end
		for _, part in ipairs(parts) do
			local own, what = part.element, part.what
			if own and what == "table-caption" then
				made.captions[#made.captions + 1] = box_of(own, part.style)
			elseif own and what == "table-column" then made.columns[#made.columns + 1] = { style = part.style, span = count_of(own.attributes.span, 1000), group = nil }
			elseif own and what == "table-column-group" then
				local has_any = false
				for _, node in ipairs(own.child_nodes) do
					local column = node.discriminator == "element" and styling.get_computed_style(node).style
					if node.discriminator == "element" then
						if column and column.display == "table-column" then
							made.columns[#made.columns + 1], has_any = { style = column, span = count_of(node.attributes.span, 1000), group = part.style }, true
						end
					else end
				end
				if not has_any then made.columns[#made.columns + 1] = { style = part.style, span = count_of(own.attributes.span, 1000), group = part.style } end
			elseif own and (what == "table-header-group" or what == "table-row-group" or what == "table-footer-group") then
				end_rows()
				-- Only the first of each goes to the top or bottom.
				local where = "table-row-group"
				--: is(where, OneOf("table-header-group", "table-row-group", "table-footer-group"))
				if what == "table-header-group" and not has_header then where, has_header = "table-header-group", true
				elseif what == "table-footer-group" and not has_footer then where, has_footer = "table-footer-group", true end
				made.groups[#made.groups + 1] = group_of(part.style, own, parts_in(own, part.style), where)
			else rows[#rows + 1] = part end
		end
		end_rows()
		local ordered = {}
		--: is(ordered, List(Group))
		for _, group in ipairs(made.groups) do if group.what == "table-header-group" then ordered[#ordered + 1] = group end end
		for _, group in ipairs(made.groups) do if group.what == "table-row-group" then ordered[#ordered + 1] = group end end
		for _, group in ipairs(made.groups) do if group.what == "table-footer-group" then ordered[#ordered + 1] = group end end
		made.groups = ordered
		return { style = style, element = element, is_own = true, what = made, marker = nil }
	end

	function table_of(element, style)
		--: is(element, Element); is(style, Style)
		--: returns(Box)
		return make_table_around(style, element, parts_in(element, style))
	end

	-- The texts in their order --------------------------------------------------------------------------------------------------

	local function number_all(box)
		--: is(box, Box)
		--: returns()
		local what = box.what
		if what.discriminator == "lines" then
			texts[#texts + 1] = { box = box, lines = what }
			what.number = #texts
			for _, piece in ipairs(what.pieces) do
				if piece.discriminator == "atom" then number_all(piece.box) else end
			end
		elseif what.discriminator == "blocks" then for _, one in ipairs(what.all) do number_all(one) end
		elseif what.discriminator == "table" then
			for _, one in ipairs(what.captions) do number_all(one) end
			for _, group in ipairs(what.groups) do for _, row in ipairs(group.rows) do for _, cell in ipairs(row.cells) do number_all(cell.box) end end end
		else return end
	end

	local root = box_of(page.root, styling.get_computed_style(page.root).style)
	number_all(root)
	return { root = root, texts = texts }
end

return M
