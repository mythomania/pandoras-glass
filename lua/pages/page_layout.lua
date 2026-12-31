-- Lays a page out (CSS 2.2, 8 to 10): which boxes are where. A page is a row of leaves, one below the other, such as a paragraph or a table: what is around them only adds room and what is drawn
-- behind. So a long one can be laid out piece by piece.
--
--   laid.new(boxed, options) -> Layer. boxed: pages.box_tree' tree
--   layer.flow(width, height) -> Flow: of the whole page. height: of what it's seen through
--   leaf.lay() -> Placed: x from the left edge of the page, y from the top of the leaf. laid.behind(flow, number, h) -> what is drawn behind that leaf, the same way; h: how high it is
--   layer.whole(flow) -> Placed: all of it at once
--   layer.text(number) -> what a text of the page says, as inline.Prepared has it
local boxes = require("pages.box_tree")
local fonts = require("pages.fonts")
local inline = require("pages.inline_formatting")
local laying = require("pages.formulas.formula_layout")
local placed = require("pages.layout_boxes")
local properties = require("pages.properties")
local tables = require("pages.tables")
local tree = require("pages.dom_tree")
local values = require("pages.css_values")

local M = {}

local floor, max, min, huge = math.floor, math.max, math.min, math.huge

--: local Style = properties.Style
--: local Element = tree.Element
--: local Placed = placed.Placed
--: local Box = boxes.Box
--: Two = { Number, Number }
-- picture: how wide and high the picture of an element is by itself, in CSS pixels; nil: there is none, or not yet.
-- scales_limited_pictures: If max-width limits a picture that has a width and a height, its height shrinks along, instead of staying as in
-- browsers.
-- is_picture_missing: Whether the picture of an element can't be loaded, as opposed to not having arrived yet.
--: Options = { fonts = fonts.Fonts, is_old = Boolean, is_quirky = Boolean, scales_limited_pictures = Boolean, picture = Function({ Element }, { Optional(Two) }), is_picture_missing = Function({ Element }, { Boolean }), formula = Function({ Element, Style }, { laying.Laid }) }
-- A box around leaves. before: from its top to that of the first leaf in it. after: from the bottom of the last one to its own. first, last: of its leaves.
--: Container = { style = Style, element = Optional(Element), is_own = Boolean, x = Number, w = Number, before = Number, after = Number, first = Number, last = Number }
-- above: how much room is above it. around: the containers it is in, the outer ones first. from, to: the first and last text in it; from is higher if it has none.
--: Leaf = { above = Number, x = Number, w = Number, around = List(Container), lay = Function({}, { Placed }), from = Number, to = Number, element = Optional(Element) }
-- below: the room below the last leaf. lead: the margin above that belongs to what is around it, unless this holds its margins in; trail: the one below.
-- usual: the largest that is only the usual one of its element. is_edge: at the edge of an old page or of a cell in one, where those don't count.
--: Margin = { more = Number, less = Number, usual = Number, is_edge = Boolean }
--: Flow = { leaves = List(Leaf), containers = List(Container), waiting = List(Waiting), below = Number, lead = Margin, trail = Margin }
--: Layer = { flow = Function({ Number, Number }, { Flow }), whole = Function({ Flow, Number }, { Placed }), text = Function({ Number }, { inline.Prepared }) }
-- What stands before a list item and waits for the first line in there. depth: how many containers are open around what is in the item.
--: Waiting = { marker = boxes.Marker, edge = Number, is_rtl = Boolean, depth = Number }

local function sum(margin)
	--: is(margin, Margin)
	--: returns(Number)
	return (margin.is_edge and margin.more or max(margin.more, margin.usual)) + margin.less
end

local function none(is_edge)
	--: is(is_edge, Boolean)
	--: returns(Margin)
	return { more = 0, less = 0, usual = 0, is_edge = is_edge }
end

local function join_all(margin, other)
	--: is(margin, Margin); is(other, Margin)
	--: returns()
	margin.more, margin.less = max(margin.more, other.more), min(margin.less, other.less)
	if not other.is_edge then margin.usual = max(margin.usual, other.usual) end
end

local function join(margin, value, is_usual)
	--: is(margin, Margin); is(value, Number); is(is_usual, Boolean)
	--: returns()
	if is_usual and value > 0 then margin.usual = max(margin.usual, value) elseif value > 0 then margin.more = max(margin.more, value) else margin.less = min(margin.less, value) end
end

function M.layout_container_backgrounds(flow, number, h)
	--: is(flow, Flow); is(number, Number); is(h, Number)
	--: returns(List(Placed))
	local out, leaf = {}, flow.leaves[number]
	--: is(out, List(Placed))
	if not leaf then return out end
	for _, one in ipairs(leaf.around) do
		local top, bottom = -leaf.above, h
		if one.first == number then top = -one.before end
		if one.last == number then bottom = h + one.after end
		local own = placed.new(one.x, top, one.w, bottom - top)
		own.style, own.element, own.has_top, own.has_bottom, own.is_visible = one.is_own and one.style or nil, one.element, one.first == number, one.last == number, one.style.is_visible
		out[#out + 1] = own
	end
	return out
end

-- What stands for a picture that isn't there.
local function label_box(box, what)
	--: is(box, Box); is(what, boxes.Replaced)
	--: returns(Box)
	local style = properties.inherited(box.style)
	style.display = "block"
	local lines = { discriminator = "lines", pieces = { { discriminator = "text", text = what.label, style = style, element = box.element, is_opaque = false } }, number = 0 }
	--: is(lines, boxes.Lines)
	return { style = style, element = nil, is_own = false, what = lines, marker = nil }
end

-- What is in a box, without what is around it.
local function bare(box)
	--: is(box, Box)
	--: returns(Box)
	return { style = box.style, element = nil, is_own = false, what = box.what, marker = nil }
end

-- The same box, as wide as that, and without margins.
local function held(box, w)
	--: is(box, Box); is(w, Number)
	--: returns(Box)
	local own = properties.inherited(box.style)
	for _, name in ipairs(properties.names()) do properties.copy(name, own, box.style) end
	local none = { px = 0, percent = 0 }
	--: is(none, values.Length)
	own.display, own.width, own.has_border_box, own.least_w, own.most_w, own.opacity, own.decorations = "inline-block", { px = w, percent = 0 }, true, none, nil, box.style.opacity, box.style.decorations
	own.margin_left, own.margin_right, own.margin_top, own.margin_bottom = none, none, none, none
	return { style = own, element = box.element, is_own = true, what = box.what, marker = nil }
end

function M.new(boxed, options)
	--: is(boxed, boxes.Tree); is(options, Options)
	--: returns(Layer)
	local prepared = weak_map()
	--: is(prepared, Map(boxes.Lines, inline.Prepared))
	local atom_places = weak_map()
	--: is(atom_places, Map(inline.Atom, Placed))
	local inside, atom_of, block_widths, inner_widths, thing

	local function read(box, lines)
		--: is(box, Box); is(lines, boxes.Lines)
		--: returns(inline.Prepared)
		local known = prepared[lines]
		if known then return known end
		local pieces = {}
		--: is(pieces, List(inline.Piece))
		for i, piece in ipairs(lines.pieces) do
			if piece.discriminator == "atom" then pieces[i] = { discriminator = "atom", style = piece.style, element = piece.element, atom = atom_of(piece.box) } else pieces[i] = piece end
		end
		local made = inline.read(pieces, box.style, { fonts = options.fonts, is_old = options.is_old, language = boxes.language })
		prepared[lines] = made
		return made
	end

	-- Sizes -------------------------------------------------------------------------------------------------------------------

	-- A width or height with its border and padding. more: how much these are.
	local function outer(style, length, of, more)
		--: is(style, Style); is(length, values.Length); is(of, Number); is(more, Number)
		--: returns(Number)
		local own = placed.resolve_length(length, of)
		return style.has_border_box and max(own, more) or max(0, own) + more
	end

	-- Of something with a size of its own, with border and padding.
	local function size_of(box, what, avail)
		--: is(box, Box); is(what, boxes.Replaced); is(avail, Number)
		--: returns(Number, Number)
		local style = box.style
		local edges = placed.edges(style, avail)
		local across, down = edges.left + edges.right, edges.top + edges.bottom
		local natural, own, marker = nil, what.element.attributes, box.marker
		--: is(natural, Optional(Two))
		if marker then
			local font = options.fonts.of(style.families, style.weight, style.is_italic)
			local size = properties.shown_size(style)
			local metrics = font.metrics(size)
			local is_arrow = marker.symbol == "open" or marker.symbol == "closed"
			local w = is_arrow and size * 0.66 + size * 0.4 or floor((floor(metrics.ascent * 2 / 3) + 1) / 2) + 1 + floor(size)
			return w, metrics.ascent + metrics.descent
		end
		if what.kind == "picture" then natural = options.picture(what.element)
		elseif what.kind == "check" then natural = { 13, 13 }
		elseif what.kind == "formula" then
			local laid = options.formula(what.element, style)
			return laid.w + across, laid.ascent + laid.descent + down
		else
			local w, h = tonumber((own.width or ""):match("^%s*([%d.]+)%s*p?x?%s*$") or ""), tonumber((own.height or ""):match("^%s*([%d.]+)%s*p?x?%s*$") or "")
			natural = { w or 300, h or what.element.name == "audio" and 54 or 150 }
		end
		local width, height, least_width = style.width, style.height, style.least_w
		if height and height.percent ~= 0 then height = nil end
		if avail == huge then
			if width and width.percent ~= 0 then width = nil end
			if least_width.percent ~= 0 then least_width = properties.ZERO end
		end
		local w = width and outer(style, width, avail, across) - across or nil
		local h = height and outer(style, height, 0, down) - down or nil
		if not natural then
			-- The HTML standard, "Images": the alternative text of a picture that can't be loaded is laid out like other text, so the size meant for the picture doesn't apply.
			if what.kind == "picture" and what.label ~= "" and options.is_picture_missing(what.element) then w, h = nil, nil end
			-- Its label stands for it.
			if not w or not h then
				local label = inside(label_box(box, what), max(0, w or avail - across))
				w, h = w or min(label.content_w, max(0, avail - across)), h or label.h
			end
			return w + across, h + down
		end
		local natural_w, natural_h = natural[1], natural[2]
		local ratio = natural_h > 0 and natural_w > 0 and natural_w / natural_h or nil
		local has_w, has_h = w ~= nil, h ~= nil
		if not w then w = h and ratio and h * ratio or natural_w end
		if not h then h = has_w and ratio and w / ratio or natural_h end
		local least_w, least_h = outer(style, least_width, avail, across) - across, outer(style, style.least_h, 0, down) - down
		local most_w = style.most_w and outer(style, style.most_w, avail, across) - across or huge
		local most_h = style.most_h and style.most_h.percent == 0 and outer(style, style.most_h, 0, down) - down or huge
		if ratio and not has_w and not has_h then
			-- CSS 2.2, 10.4: what is too big or too small keeps its shape.
			local k = 1
			if w > most_w then k = min(k, most_w / w) end
			if h > most_h then k = min(k, most_h / h) end
			if k == 1 then
				if w < least_w and w > 0 then k = max(k, least_w / w) end
				if h < least_h and h > 0 then k = max(k, least_h / h) end
			end
			w, h = w * k, h * k
		elseif ratio and not has_h then
			w = max(least_w, min(w, most_w))
			h = w / ratio
		elseif ratio and not has_w then
			h = max(least_h, min(h, most_h))
			w = h * ratio
		elseif options.scales_limited_pictures and what.kind == "picture" and w > most_w then h = h * most_w / w end
		return max(least_w, min(w, most_w)) + across, max(least_h, min(h, most_h)) + down
	end

	local known_inner, known_outer = weak_map(), weak_map()
	--: is(known_inner, Map(Box, Two)); is(known_outer, Map(Box, Two))

	-- How wide what is in a box is, at least and at most.
	local made_tables = nil
	--: is(made_tables, Optional(tables.Tables))
	local function table_layer()
		--: returns(tables.Tables)
		local known = made_tables
		if known then return known end
		local made = tables.new({ inner_widths = inner_widths, inside = inside, block_widths = block_widths, block = function(box, width)
			--: is(box, Box); is(width, Number)
			local blocks = { discriminator = "blocks", all = { box } }
			--: is(blocks, boxes.Blocks)
			return inside({ style = box.style, element = nil, is_own = false, what = blocks, marker = nil }, width)
		end })
		made_tables = made
		return made
	end

	function inner_widths(box)
		--: is(box, Box)
		--: returns(Number, Number)
		local known = known_inner[box]
		if known then return known[1], known[2] end
		local what, least, most = box.what, 0, 0
		if what.discriminator == "lines" then least, most = read(box, what).widths()
		elseif what.discriminator == "blocks" then
			for _, one in ipairs(what.all) do
				local a, b = block_widths(one)
				least, most = max(least, a), max(most, b)
			end
		elseif what.discriminator == "table" then least, most = table_layer().widths(box)
		else
			local w = size_of(box, what, huge)
			least, most = w, w
		end
		known_inner[box] = { least, most }
		return least, most
	end

	-- The same with all around it, margins included.
	function block_widths(box)
		--: is(box, Box)
		--: returns(Number, Number)
		local known = known_outer[box]
		if known then return known[1], known[2] end
		local style, what = box.style, box.what
		if not box.is_own then return inner_widths(box) end
		local least, most = inner_widths(box)
		local margins = placed.resolve_length(style.margin_left, 0) + placed.resolve_length(style.margin_right, 0)
		local is_thing, is_table = what.discriminator == "replaced", what.discriminator == "table"
		if is_thing then
			if style.width and style.width.percent ~= 0 or style.most_w and style.most_w.percent ~= 0 then least = 0 end
		elseif not is_table then
			local edges = placed.edges(style, 0)
			local more = edges.left + edges.right
			least, most = least + more, most + more
			local width = style.width
			if width and width.percent == 0 then
				least = outer(style, width, 0, more)
				most = least
			end
		end
		if not is_thing then
			local more = placed.edges(style, 0)
			local highest = style.most_w
			if highest and highest.percent == 0 then
				local own = outer(style, highest, 0, more.left + more.right)
				least, most = min(least, own), min(most, own)
			end
			if style.least_w.percent == 0 and style.least_w.px > 0 then
				local own = outer(style, style.least_w, 0, more.left + more.right)
				least, most = max(least, own), max(most, own)
			end
		end
		least, most = max(0, least + margins), max(0, most + margins)
		known_outer[box] = { least, most }
		return least, most
	end

	-- How high the line of a marker is, and where its baseline is in there.
	local function line_of(style)
		--: is(style, Style)
		--: returns(Number, Number)
		local size = properties.shown_size(style)
		local metrics = options.fonts.of(style.families, style.weight, style.is_italic).metrics(size)
		local tallest = style.line_px or style.line_factor and style.line_factor * size or metrics.ascent + metrics.descent + floor(metrics.gap + 0.5)
		return tallest, metrics.ascent + floor((tallest - metrics.ascent - metrics.descent) / 2)
	end

	-- What stands before list items, beside a leaf.
	local function put_markers(into, markers, baseline)
		--: is(into, Placed); is(markers, List(Waiting)); is(baseline, Number)
		--: returns()
		for _, one in ipairs(markers) do
			local marker, style = one.marker, one.marker.style
			if marker.symbol == "" then
				local text = inline.read({ { discriminator = "text", text = marker.text, style = style, element = nil, is_opaque = false } }, style, { fonts = options.fonts, is_old = false, language = boxes.language })
				local laid = text.lay(huge)
				local own = placed.new(0, baseline - (laid.first or 0), laid.w, laid.h)
				local wide = 0
				for _, line in ipairs(laid.lines) do for _, bit in ipairs(line.texts) do wide = max(wide, bit.x + bit.w) end end
				own.x = one.is_rtl and one.edge - into.x or one.edge - into.x - wide
				local content = { discriminator = "lines", laid = laid, number = 0, atoms = {} }
				--: is(content, placed.LinesIn)
				own.content, own.style, own.is_visible = content, nil, style.is_visible
				into.children[#into.children + 1] = own
			else
				local font, size = options.fonts.of(style.families, style.weight, style.is_italic), properties.shown_size(style)
				local ascent = font.metrics(size).ascent
				local is_arrow = marker.symbol == "open" or marker.symbol == "closed"
				local back = is_arrow and size * 0.66 + 8 or floor(ascent * 2 / 3) + 8
				local own = placed.new(one.is_rtl and one.edge - into.x + back - floor((floor(ascent * 2 / 3) + 1) / 2) - 2 or one.edge - into.x - back, baseline, size, 0)
				local content = { discriminator = "symbol", name = marker.symbol }
				--: is(content, placed.Symbol)
				own.content, own.is_visible = content, style.is_visible
				local bare = properties.inherited(style)
				own.style = bare
				into.children[#into.children + 1] = own
			end
		end
	end

	-- Rows of leaves ----------------------------------------------------------------------------------------------------------

	local place

	local function numbers(box)
		--: is(box, Box)
		--: returns(Number, Number)
		local from, to, what = huge, 0, box.what
		if what.discriminator == "lines" then
			from, to = what.number, what.number
			for _, piece in ipairs(what.pieces) do
				if piece.discriminator == "atom" then
					local _, last = numbers(piece.box)
					to = max(to, last)
				else end
			end
		elseif what.discriminator == "blocks" then
			for _, one in ipairs(what.all) do
				local a, b = numbers(one)
				from, to = min(from, a), max(to, b)
			end
		elseif what.discriminator == "table" then
			for _, one in ipairs(what.captions) do
				local a, b = numbers(one)
				from, to = min(from, a), max(to, b)
			end
			for _, group in ipairs(what.groups) do
				for _, row in ipairs(group.rows) do
					for _, cell in ipairs(row.cells) do
						local a, b = numbers(cell.box)
						from, to = min(from, a), max(to, b)
					end
				end
			end
		else return from, to end
		return from, to
	end

	-- Whether a box holds the margins of what is in it.
	local function holds(style)
		--: is(style, Style)
		--: returns(Boolean)
		return style.display == "flow-root" or style.overflow_x ~= "visible" and style.overflow_x ~= "clip" or style.overflow_y ~= "visible" and style.overflow_y ~= "clip" or style.display:find("^table") ~= nil or style.display == "inline-block"
	end

	local function edge_of(box)
		--: is(box, Box)
		--: returns(String)
		local name = options.is_quirky and box.element and box.element.name or ""
		return name == "body" and name or (name == "td" or name == "th") and "cell" or ""
	end

	-- Lays out what is in a box, as a row of leaves in a width; only what comes one after another, not what is in the leaves. tall: how high the box is, if that is known. markers: that stand beside its first line.
	-- edge: what this is the inside of, if usual margins don't count at its edge: "body", "cell", or ""
	local function flow_of(all, width, tall, around, markers, edge)
		--: is(edge, String); is(all, List(Box)); is(width, Number); is(tall, Optional(Number)); is(around, Style); is(markers, List(Waiting))
		--: returns(Flow)
		local flow = { leaves = {}, containers = {}, waiting = {}, below = 0, lead = none(false), trail = none(false) }
		--: is(flow, Flow)
		local leaves = flow.leaves
		local offset, margin, is_solid = 0, none(edge ~= ""), false
		--: is(margin, Margin)
		--: Open = { container = Container, top = Optional(Number), has_leaf = Boolean }
		local open = {}
		--: is(open, List(Open))

		local function settle()
			if is_solid then offset = offset + sum(margin) else flow.lead = margin end
			margin, is_solid = none(false), true
			for _, one in ipairs(open) do one.top = one.top or offset end
		end
		-- If there's no line in it (from is behind to), a marker waits for the next one.
		local function add_leaf(x, w, from, to, element, lay)
			--: is(x, Number); is(w, Number); is(from, Number); is(to, Number); is(element, Optional(Element)); is(lay, Function({}, { Placed }))
			--: returns()
			settle()
			local containers, known = {}, nil
			--: is(containers, List(Container)); is(known, Optional(Placed))
			local number = #leaves + 1
			for i, one in ipairs(open) do
				local own = one.container
				containers[i] = own
				if not one.has_leaf then own.before, own.first, one.has_leaf = offset - (one.top or 0), number, true end
				own.last = number
			end
			local beside = {}
			--: is(beside, List(Waiting))
			if from <= to then beside, markers = markers, beside end
			leaves[number] = { above = offset, x = x, w = w, around = containers, from = from, to = to, element = element, lay = function()
				local own = known or lay()
				if not known then
					local down = 0
					local first = own.first or own.h
					for i = #beside, 1, -1 do
						local one = beside[i]
						if one then
							-- What is right in the item goes down until the baselines are the same.
							local _, ascent = line_of(one.marker.style)
							local child = containers[one.depth + 1]
							local more = max(0, ascent - first - down - (child and child.before or 0))
							down = down + more
							for k = one.depth + 1, #containers do
								local inner = containers[k]
								if inner then inner.before = inner.before - more end
							end
						end
					end
					if down > 0 then
						local lower = placed.new(own.x, 0, own.w, own.h + down)
						lower.children[1], own.x, own.y = own, 0, down
						lower.first, lower.last = first + down, own.last and own.last + down
						own, first = lower, first + down
					end
					known = own
					if #beside > 0 then put_markers(own, beside, first) end
				end
				return own
			end }
			offset = 0
		end

		local function add(box, x, wide, high, outside)
			--: is(box, Box); is(x, Number); is(wide, Number); is(high, Optional(Number)); is(outside, Style)
			--: returns()
			local style, what = box.style, box.what
			if not box.is_own then
				if what.discriminator == "lines" then
					local from, to = numbers(box)
					add_leaf(x, wide, from, to, nil, function()
						local own = inside(box, wide)
						own.x = x
						return own
					end)
				elseif what.discriminator == "blocks" then for _, one in ipairs(what.all) do add(one, x, wide, high, outside) end else end
				return
			end
			local edges = placed.edges(style, wide)
			local across, down = edges.left + edges.right, edges.top + edges.bottom
			local left, right = style.margin_left and placed.resolve_length(style.margin_left, wide), style.margin_right and placed.resolve_length(style.margin_right, wide)
			local room = wide - (left or 0) - (right or 0)
			-- How wide it is.
			local w, h = room, 0
			local is_simple = left ~= nil and right ~= nil and not outside.is_centered_inside and not outside.is_rtl
			if what.discriminator == "table" then
				-- Where it is may not depend on that, and it means to look at all that is in it.
				if not is_simple then w = table_layer().width(box, room) end
			elseif what.discriminator == "replaced" then w, h = size_of(box, what, wide)
			else
				w = style.width and outer(style, style.width, wide, across) or max(across, room)
				local highest = style.most_w
				if highest then w = min(w, outer(style, highest, wide, across)) end
				w = max(w, outer(style, style.least_w, wide, across))
			end
			-- Where it is.
			local free = wide - w - (left or 0) - (right or 0)
			local at = x + (left or 0)
			if not left and not right then at = x + max(0, free / 2)
			elseif not left then at = x + max(0, free)
			elseif right and free ~= 0 then
				if outside.is_centered_inside then
					if outside.align == "center" then at = at + max(0, free / 2) elseif outside.align == "right" then at = at + max(0, free) end
				elseif outside.is_rtl then at = at + free end
			elseif not right and outside.is_rtl and free < 0 then at = at + free end
			-- MathML Core, 2.1.2: one that stands alone is in the middle.
			local is_formula = false
			if what.discriminator == "replaced" then is_formula = what.kind == "formula" else end
			if is_formula and is_simple then at = at + max(0, free / 2) end

			join(margin, placed.resolve_length(style.margin_top, wide), style.has_usual_top)
			local marker = box.marker
			if marker then
				local one = { marker = marker, edge = style.is_rtl and at + w or at, is_rtl = style.is_rtl, depth = #open + 1 }
				--: is(one, Waiting)
				markers[#markers + 1] = one
			end

			local height = style.height
			if height and height.percent ~= 0 and not high then height = nil end
			local is_whole = what.discriminator == "table" or what.discriminator == "replaced" or height ~= nil or style.least_h.px > 0 or style.least_h.percent > 0 and high ~= nil or style.most_h ~= nil or style.opacity < 1 or holds(style)
			if is_whole then
				local from, to = numbers(box)
				if what.discriminator == "table" then
					add_leaf(at, w, from, to, box.element, function()
						local own = table_layer().lay(box, room)
						own.x, own.opacity = at, style.opacity
						return own
					end)
				elseif what.discriminator == "replaced" then
					add_leaf(at, w, from, to, box.element, function()
						local own = thing(box, what, w, h, wide)
						own.x = at
						return own
					end)
				else
					local own_h = height and outer(style, height, high or 0, down) or nil
					local least, most = outer(style, style.least_h, high or 0, down), style.most_h and (style.most_h.percent == 0 or high) and outer(style, style.most_h, high or 0, down) or huge
					if not (style.least_h.px > 0 or style.least_h.percent > 0 and high) then least = 0 end
					local is_holding = holds(style)
					local beside = {}
					--: is(beside, List(Waiting))
					if marker then
						-- The one that was put there above.
						table.remove(markers)
						local own = { marker = marker, edge = (style.is_rtl and w or 0) - edges.left, is_rtl = style.is_rtl, depth = 0 }
						--: is(own, Waiting)
						beside[1] = own
					end
					local inner = flow_of({ bare(box) }, w - across, own_h and max(0, max(least, min(own_h, most)) - down) or nil, style, beside, edge_of(box))
					if #inner.leaves == 0 and not marker and not is_holding and down == 0 and least == 0 and (own_h or 0) == 0 then
						-- Nothing is in it: the margins above and below are one.
						for _, one in ipairs({ inner.lead, inner.trail }) do
							join_all(margin, one)
						end
						join(margin, placed.resolve_length(style.margin_bottom, wide), style.has_usual_bottom)
						return
					end
					local lead, trail = not is_holding and edges.top == 0, not is_holding and edges.bottom == 0
					if lead then
						join_all(margin, inner.lead)
					end
					add_leaf(at, w, from, to, box.element, function()
						local content = place(inner, w - across, not lead, not trail)
						local tallest = max(least, min(own_h or content.h + down, most))
						local own = placed.new(at, 0, w, tallest)
						own.style, own.element, own.opacity, own.is_visible = style, box.element, style.opacity, style.is_visible
						own.is_cut = style.overflow_x ~= "visible" or style.overflow_y ~= "visible"
						content.x, content.y = edges.left, edges.top
						own.children[1] = content
						if #inner.waiting > 0 then
							-- There is no line in the item.
							local line, ascent = line_of(style)
							if not own_h then own.h = max(own.h, min(line + down, most)) end
							put_markers(content, inner.waiting, ascent)
						end
						own.first, own.last = content.first and content.first + edges.top, content.last and content.last + edges.top
						-- The last baseline of what could scroll is the edge of its margin (CSS Align 3, 9.1).
						if style.overflow_x ~= "visible" and style.overflow_x ~= "clip" then own.last = tallest + placed.resolve_length(style.margin_bottom, wide) end
						return own
					end)
					if trail and not own_h then
						join_all(margin, inner.trail)
					end
				end
				join(margin, placed.resolve_length(style.margin_bottom, wide), style.has_usual_bottom)
				return
			end

			local container = { style = style, element = box.element, is_own = true, x = at, w = w, before = 0, after = 0, first = 0, last = 0 }
			--: is(container, Container)
			local new = { container = container, top = nil, has_leaf = false }
			--: is(new, Open)
			local place = #open + 1
			open[place] = new
			local mine = open[place]
			-- The outermost one holds the margins of what's in it, but can be laid out piece by piece all the same.
			local is_root = box == boxed.root
			if edges.top > 0 or is_root then
				settle()
				offset = offset + edges.top
			end
			if not margin.is_edge and edge_of(box) ~= "" then margin.is_edge, margin.usual = true, 0 end
			local inner_x, inner_w = at + edges.left, w - across
			if what.discriminator == "lines" then
				local from, to = numbers(box)
				add_leaf(inner_x, inner_w, from, to, nil, function()
					local own = inside(box, inner_w)
					own.x = inner_x
					return own
				end)
			elseif what.discriminator == "blocks" then for _, one in ipairs(what.all) do add(one, inner_x, inner_w, nil, style) end else end
			if marker and not mine.has_leaf then
				-- Nothing is in it, but it has its line all the same.
				local tallest, ascent = line_of(style)
				add_leaf(inner_x, inner_w, huge, 0, nil, function()
					local own = placed.new(inner_x, 0, inner_w, tallest)
					own.first = ascent
					return own
				end)
			end
			if marker then
				-- Or there is no line in what is in it, and it's as high as one at least.
				for i, one in ipairs(markers) do
					if one.marker == marker then
						table.remove(markers, i)
						local tallest, ascent = line_of(style)
						local high = container.before
						for k = container.first, #leaves do
							local leaf = leaves[k]
							if leaf then high = high + (k > container.first and leaf.above or 0) + leaf.lay().h end
						end
						offset = offset + max(0, tallest + edges.top - high)
						local leaf = leaves[container.first]
						if leaf then put_markers(leaf.lay(), { one }, ascent + edges.top - container.before) end
						break
					end
				end
			end
			if edges.bottom > 0 or is_root or edges.top > 0 and not mine.has_leaf then
				if not mine.has_leaf then add_leaf(inner_x, inner_w, huge, 0, nil, function() return placed.new(inner_x, 0, inner_w, 0) end) else settle() end
				offset = offset + edges.bottom
			end
			mine.container.after = offset
			if mine.has_leaf then flow.containers[#flow.containers + 1] = container end
			for i = #open, 1, -1 do
				if open[i] == mine then
					table.remove(open, i)
					break
				end
			end
			join(margin, placed.resolve_length(style.margin_bottom, wide), style.has_usual_bottom)
		end

		for _, one in ipairs(all) do add(one, 0, width, tall, around) end
		flow.below, flow.trail, flow.waiting = offset, margin, markers
		if edge == "cell" then flow.trail.is_edge = true end
		if not is_solid then flow.lead, flow.trail = margin, none(false) end
		return flow
	end

	-- All leaves of a flow in their places. has_lead, has_trail: whether the margins at its top and bottom are in it.
	function place(flow, width, has_lead, has_trail)
		--: is(flow, Flow); is(width, Number); is(has_lead, Boolean); is(has_trail, Boolean)
		--: returns(Placed)
		local whole = placed.new(0, 0, width, 0)
		local y = has_lead and sum(flow.lead) or 0
		local widest = 0
		local shown = {}
		--: is(shown, Map(Container, Placed))
		for number, leaf in ipairs(flow.leaves) do
			y = y + leaf.above
			-- First of all, as it can change where the boxes around it begin.
			local laid = leaf.lay()
			for _, one in ipairs(leaf.around) do
				if one.first == number then
					local own = placed.new(one.x, y - one.before, one.w, 0)
					own.style, own.element, own.is_visible = one.style, one.element, one.style.is_visible
					shown[one] = own
					whole.children[#whole.children + 1] = own
				end
			end
			local own = laid
			own.y = y
			whole.children[#whole.children + 1] = own
			if own.first and not whole.first then whole.first = y + own.first end
			if own.last then whole.last = y + own.last end
			widest = max(widest, own.x + own.content_w)
			y = y + own.h
			for _, one in ipairs(leaf.around) do
				local box = one.last == number and shown[one]
				if box then box.h = y + one.after - box.y end
			end
		end
		y = y + flow.below
		if has_trail and #flow.leaves > 0 then y = y + sum(flow.trail) end
		whole.h, whole.content_h, whole.content_w = max(0, y), max(0, y), widest
		return whole
	end

	-- What is in a box, laid out in a width: its margins are in it.
	function inside(box, width)
		--: is(box, Box); is(width, Number)
		--: returns(Placed)
		local what = box.what
		if what.discriminator == "lines" then
			local laid = read(box, what).lay(width)
			local own = placed.new(0, 0, width, laid.h)
			local content = { discriminator = "lines", laid = laid, number = what.number, atoms = {} }
			--: is(content, placed.LinesIn)
			for _, line in ipairs(laid.lines) do
				for _, bit in ipairs(line.atoms) do
					local one = atom_places[bit.atom]
					if one then content.atoms[bit] = one end
				end
			end
			own.content, own.content_w, own.first, own.last = content, laid.w, laid.first, laid.last
			return own
		end
		local all = what.discriminator == "blocks" and what.all or { box }
		--: is(all, List(Box))
		return place(flow_of(all, width, nil, box.style, {}, edge_of(box)), width, true, true)
	end

	-- The box of something that isn't made of text, or of what stands for it.
	function thing(box, what, w, h, avail)
		--: is(box, Box); is(what, boxes.Replaced); is(w, Number); is(h, Number); is(avail, Number)
		--: returns(Placed)
		local style = box.style
		local own = placed.new(0, 0, w, h)
		local edges = placed.edges(style, avail)
		own.style, own.element, own.opacity, own.is_visible = style, box.element, style.opacity, style.is_visible
		own.content_x, own.content_y, own.content_w, own.content_h = edges.left, edges.top, w - edges.left - edges.right, h - edges.top - edges.bottom
		local marker = box.marker
		if marker then
			local font = options.fonts.of(style.families, style.weight, style.is_italic)
			local content = { discriminator = "symbol", name = marker.symbol }
			--: is(content, placed.Symbol)
			own.content, own.first, own.last = content, font.metrics(properties.shown_size(style)).ascent, font.metrics(properties.shown_size(style)).ascent
			own.content_x, own.content_y = -1, own.first or 0
			return own
		end
		if what.kind == "picture" and not options.picture(what.element) then
			local label = inside(label_box(box, what), max(0, own.content_w))
			label.x, label.y, own.is_cut = edges.left, edges.top, true
			own.children[1] = label
			if label.first then own.first, own.last = label.first + edges.top, (label.last or label.first) + edges.top end
			return own
		end
		local content = { discriminator = "thing", kind = what.kind, element = what.element, label = what.label }
		--: is(content, placed.Thing)
		own.content = content
		if what.kind == "formula" then
			local laid = options.formula(what.element, style)
			own.first, own.last = edges.top + laid.ascent, edges.top + laid.ascent
		end
		return own
	end

	-- What stands in a line like a letter.
	function atom_of(box)
		--: is(box, Box)
		--: returns(inline.Atom)
		local style, what = box.style, box.what
		local key = nil
		--: is(key, Optional(inline.Atom))
		local function lay(room)
			--: is(room, Number)
			--: returns(inline.Size)
			local left, right, top, bottom = placed.resolve_length(style.margin_left, room), placed.resolve_length(style.margin_right, room), placed.resolve_length(style.margin_top, room), placed.resolve_length(style.margin_bottom, room)
			if box.marker then left, right, top, bottom = 0, 0, 0, 0 end
			local own = nil
			--: is(own, Optional(Placed))
			local is_flat = false
			if what.discriminator == "replaced" then
				local w, h = size_of(box, what, room)
				own = thing(box, what, w, h, room)
				is_flat = what.kind ~= "formula" and not box.marker and #own.children == 0
			elseif what.discriminator == "table" then
				own = table_layer().lay(box, max(0, room - left - right))
				own.last = own.first
			else
				local edges = placed.edges(style, room)
				local across = edges.left + edges.right
				local least, most = inner_widths(box)
				local w = style.width and outer(style, style.width, room, across) or min(max(least, room - left - right - across), most) + across
				if style.most_w then w = min(w, outer(style, style.most_w, room, across)) end
				w = max(w, outer(style, style.least_w, room, across))
				local plain = placed.new(0, 0, 0, 0)
				-- A block that says it holds its margins, as wide as that.
				local flow = flow_of({ held(box, w) }, w, nil, style, {}, "")
				local first = flow.leaves[1]
				own = first and first.lay() or plain
				is_flat = style.overflow_x ~= "visible" and style.overflow_x ~= "clip" or own.last == nil
			end
			local offset = placed.new(0, 0, own.w + left + right, own.h + top + bottom)
			own.x, own.y = left, top
			offset.children[1] = own
			local own_key = key
			if own_key then atom_places[own_key] = offset end
			-- What is to be ticked stands on its border, not on its margin.
			local is_check = false
			if what.discriminator == "replaced" then is_check = what.kind == "check" else end
			return { w = offset.w, h = offset.h, baseline = is_check and offset.h - bottom or is_flat and offset.h or top + (own.last or own.h) }
		end
		local atom = { widths = function() return block_widths(box) end, lay = lay }
		--: is(atom, inline.Atom)
		key = atom
		return atom
	end

	return {
		flow = function(width, height)
			--: is(width, Number); is(height, Number)
			return flow_of({ boxed.root }, width, height, boxed.root.style, {}, "")
		end,
		whole = function(flow, width)
			--: is(flow, Flow); is(width, Number)
			return place(flow, width, true, true)
		end,
		text = function(number)
			--: is(number, Number)
			local one = boxed.texts[number]
			if not one then error("there is no text " .. number, 0) end
			return read(one.box, one.lines)
		end,
	}
end

return M
