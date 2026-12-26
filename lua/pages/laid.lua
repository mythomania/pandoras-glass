-- Lays a page out (CSS 2.2, 8 to 10): which boxes are where. A page is a row of leaves, one below the other, such as a paragraph or a table: what is around them only adds room and what is drawn
-- behind. So a long one can be laid out piece by piece.
--
--   laid.new(boxed, options) -> Layer. boxed: pages.boxes' tree
--   layer.flow(width, height) -> Flow: of the whole page. height: of what it's seen through
--   leaf.lay() -> Placed: x from the left edge of the page, y from the top of the leaf. laid.behind(flow, number, h) -> what is drawn behind that leaf, the same way; h: how high it is
--   layer.whole(flow) -> Placed: all of it at once
--   layer.text(number) -> what a text of the page says, as inline.Prepared has it
local boxes = require("pages.boxes")
local fonts = require("pages.fonts")
local inline = require("pages.inline")
local laying = require("pages.formulas.laid")
local placed = require("pages.placed")
local properties = require("pages.properties")
local tables = require("pages.tables")
local tree = require("pages.tree")
local values = require("pages.values")

local M = {}

local floor, max, min, huge = math.floor, math.max, math.min, math.huge

--: local Style = properties.Style
--: local Element = tree.Element
--: local Placed = placed.Placed
--: local Box = boxes.Box
--: Two = { Number, Number }
-- picture: how wide and high the picture of an element is by itself, in CSS pixels; nil: there is none, or not yet.
--: Options = { fonts = fonts.Fonts, is_old = Boolean, picture = Function({ Element }, { Optional(Two) }), formula = Function({ Element, Style }, { laying.Laid }) }
-- A box around leaves. before: from its top to that of the first leaf in it. after: from the bottom of the last one to its own. first, last: of its leaves.
--: Container = { style = Style, element = Optional(Element), is_own = Boolean, x = Number, w = Number, before = Number, after = Number, first = Number, last = Number }
-- above: how much room is above it. around: the containers it is in, the outer ones first. from, to: the first and last text in it; from is higher if it has none.
--: Leaf = { above = Number, x = Number, w = Number, around = List(Container), lay = Function({}, { Placed }), from = Number, to = Number, element = Optional(Element) }
-- below: the room below the last leaf. lead: the margin above that belongs to what is around it, unless this holds its margins in; trail: the one below.
--: Margin = { more = Number, less = Number }
--: Flow = { leaves = List(Leaf), containers = List(Container), below = Number, lead = Margin, trail = Margin }
--: Layer = { flow = Function({ Number, Number }, { Flow }), whole = Function({ Flow, Number }, { Placed }), text = Function({ Number }, { inline.Prepared }) }
--: Waiting = { marker = boxes.Marker, edge = Number, is_rtl = Boolean }

local function sum(margin)
	--: is(margin, Margin)
	return margin.more + margin.less
end

local function join(margin, value)
	--: is(margin, Margin); is(value, Number)
	if value > 0 then margin.more = max(margin.more, value) else margin.less = min(margin.less, value) end
end

function M.behind(flow, number, h)
	--: is(flow, Flow); is(number, Number); is(h, Number)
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
--: is_function(M.behind, { Flow, Number, Number }, { List(Placed) })

-- What stands for a picture that isn't there.
local function label_box(box, what)
	--: is(box, Box); is(what, boxes.Replaced)
	local style = properties.inherited(box.style)
	style.display = "block"
	local lines = { is = "lines", pieces = { { is = "text", text = what.label, style = style, element = box.element, is_opaque = false } }, number = 0 }
	--: is(lines, boxes.Lines)
	return { style = style, element = nil, is_own = false, what = lines, marker = nil }
end
--: is_function(label_box, { Box, boxes.Replaced }, { Box })

-- What is in a box, without what is around it.
local function bare(box)
	--: is(box, Box)
	return { style = box.style, element = nil, is_own = false, what = box.what, marker = nil }
end
--: is_function(bare, { Box }, { Box })

-- The same box, as wide as that, and without margins.
local function held(box, w)
	--: is(box, Box); is(w, Number)
	local own = properties.inherited(box.style)
	for _, name in ipairs(properties.names()) do properties.copy(name, own, box.style) end
	local none = { px = 0, percent = 0 }
	--: is(none, values.Length)
	own.display, own.width, own.has_border_box, own.least_w, own.most_w, own.opacity, own.decorations = "inline-block", { px = w, percent = 0 }, true, none, nil, box.style.opacity, box.style.decorations
	own.margin_left, own.margin_right, own.margin_top, own.margin_bottom = none, none, none, none
	return { style = own, element = box.element, is_own = true, what = box.what, marker = nil }
end
--: is_function(held, { Box, Number }, { Box })

function M.new(boxed, options)
	--: is(boxed, boxes.Tree); is(options, Options)
	local prepared = weak_map()
	--: is(prepared, Map(boxes.Lines, inline.Prepared))
	local atom_places = weak_map()
	--: is(atom_places, Map(inline.Atom, Placed))
	local inside, atom_of, block_widths, inner_widths, thing

	local function read(box, lines)
		--: is(box, Box); is(lines, boxes.Lines)
		local known = prepared[lines]
		if known then return known end
		local pieces = {}
		--: is(pieces, List(inline.Piece))
		for i, piece in ipairs(lines.pieces) do
			if piece.is == "atom" then pieces[i] = { is = "atom", style = piece.style, element = piece.element, atom = atom_of(piece.box) } else pieces[i] = piece end
		end
		local made = inline.read(pieces, box.style, { fonts = options.fonts, is_old = options.is_old, language = boxes.language })
		prepared[lines] = made
		return made
	end
	--: is_function(read, { Box, boxes.Lines }, { inline.Prepared })

	-- Sizes -------------------------------------------------------------------------------------------------------------------

	-- A width or height with its border and padding. more: how much these are.
	local function outer(style, length, of, more)
		--: is(style, Style); is(length, values.Length); is(of, Number); is(more, Number)
		local own = placed.at(length, of)
		return style.has_border_box and max(own, more) or max(0, own) + more
	end

	-- Of something with a size of its own, with border and padding.
	local function size_of(box, what, avail)
		--: is(box, Box); is(what, boxes.Replaced); is(avail, Number)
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
		local width, height = style.width, style.height
		if height and height.percent ~= 0 then height = nil end
		local w = width and outer(style, width, avail, across) - across or nil
		local h = height and outer(style, height, 0, down) - down or nil
		if not natural then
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
		local least_w, least_h = outer(style, style.least_w, avail, across) - across, outer(style, style.least_h, 0, down) - down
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
		end
		return max(least_w, min(w, most_w)) + across, max(least_h, min(h, most_h)) + down
	end
	--: is_function(size_of, { Box, boxes.Replaced, Number }, { Number, Number })

	local known_inner, known_outer = weak_map(), weak_map()
	--: is(known_inner, Map(Box, Two)); is(known_outer, Map(Box, Two))

	-- How wide what is in a box is, at least and at most.
	local made_tables = nil
	--: is(made_tables, Optional(tables.Tables))
	local function table_layer()
		local known = made_tables
		if known then return known end
		local made = tables.new({ inner_widths = inner_widths, inside = inside, block_widths = block_widths, block = function(box, width)
			--: is(box, Box); is(width, Number)
			local blocks = { is = "blocks", all = { box } }
			--: is(blocks, boxes.Blocks)
			return inside({ style = box.style, element = nil, is_own = false, what = blocks, marker = nil }, width)
		end })
		made_tables = made
		return made
	end
	--: is_function(table_layer, {}, { tables.Tables })

	function inner_widths(box)
		--: is(box, Box)
		local known = known_inner[box]
		if known then return known[1], known[2] end
		local what, least, most = box.what, 0, 0
		if what.is == "lines" then least, most = read(box, what).widths()
		elseif what.is == "blocks" then
			for _, one in ipairs(what.all) do
				local a, b = block_widths(one)
				least, most = max(least, a), max(most, b)
			end
		elseif what.is == "table" then least, most = table_layer().widths(box)
		else
			local w = size_of(box, what, huge)
			least, most = w, w
		end
		known_inner[box] = { least, most }
		return least, most
	end
	--: is_function(inner_widths, { Box }, { Number, Number })

	-- The same with all around it, margins included.
	function block_widths(box)
		--: is(box, Box)
		local known = known_outer[box]
		if known then return known[1], known[2] end
		local style, what = box.style, box.what
		if not box.is_own then return inner_widths(box) end
		local least, most = inner_widths(box)
		local margins = placed.at(style.margin_left, 0) + placed.at(style.margin_right, 0)
		local is_thing, is_table = what.is == "replaced", what.is == "table"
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
	--: is_function(block_widths, { Box }, { Number, Number })

	-- What stands before list items, beside a leaf.
	local function put_markers(into, markers)
		--: is(into, Placed); is(markers, List(Waiting))
		for _, one in ipairs(markers) do
			local marker, style = one.marker, one.marker.style
			local baseline = into.first or into.h
			if marker.symbol == "" then
				local text = inline.read({ { is = "text", text = marker.text, style = style, element = nil, is_opaque = false } }, style, { fonts = options.fonts, is_old = false, language = boxes.language })
				local laid = text.lay(huge)
				local own = placed.new(0, baseline - (laid.first or 0), laid.w, laid.h)
				local wide = 0
				for _, line in ipairs(laid.lines) do for _, bit in ipairs(line.texts) do wide = max(wide, bit.x + bit.w) end end
				own.x = one.is_rtl and one.edge - into.x or one.edge - into.x - wide
				local content = { is = "lines", laid = laid, number = 0, atoms = {} }
				--: is(content, placed.LinesIn)
				own.content, own.style, own.is_visible = content, nil, style.is_visible
				into.children[#into.children + 1] = own
			else
				local font, size = options.fonts.of(style.families, style.weight, style.is_italic), properties.shown_size(style)
				local ascent = font.metrics(size).ascent
				local is_arrow = marker.symbol == "open" or marker.symbol == "closed"
				local back = is_arrow and size * 0.66 + 8 or floor(ascent * 2 / 3) + 8
				local own = placed.new(one.is_rtl and one.edge - into.x + back - floor((floor(ascent * 2 / 3) + 1) / 2) - 2 or one.edge - into.x - back, baseline, size, 0)
				local content = { is = "symbol", name = marker.symbol }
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
		local from, to, what = huge, 0, box.what
		if what.is == "lines" then
			from, to = what.number, what.number
			for _, piece in ipairs(what.pieces) do
				if piece.is == "atom" then
					local _, last = numbers(piece.box)
					to = max(to, last)
				else end
			end
		elseif what.is == "blocks" then
			for _, one in ipairs(what.all) do
				local a, b = numbers(one)
				from, to = min(from, a), max(to, b)
			end
		elseif what.is == "table" then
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
	--: is_function(numbers, { Box }, { Number, Number })

	-- Whether a box holds the margins of what is in it.
	local function holds(style)
		--: is(style, Style)
		return style.display == "flow-root" or style.overflow_x ~= "visible" and style.overflow_x ~= "clip" or style.overflow_y ~= "visible" and style.overflow_y ~= "clip" or style.display:find("^table") ~= nil or style.display == "inline-block"
	end

	-- Lays out what is in a box, as a row of leaves in a width; only what comes one after another, not what is in the leaves. tall: how high the box is, if that is known. markers: that stand beside its first line.
	local function flow_of(all, width, tall, around, markers)
		--: is(all, List(Box)); is(width, Number); is(tall, Optional(Number)); is(around, Style); is(markers, List(Waiting))
		local flow = { leaves = {}, containers = {}, below = 0, lead = { more = 0, less = 0 }, trail = { more = 0, less = 0 } }
		--: is(flow, Flow)
		local leaves = flow.leaves
		local offset, margin, is_solid = 0, { more = 0, less = 0 }, false
		--: is(margin, Margin)
		--: Open = { container = Container, top = Optional(Number), has_leaf = Boolean }
		local open = {}
		--: is(open, List(Open))

		local function settle()
			if is_solid then offset = offset + sum(margin) else flow.lead = margin end
			margin, is_solid = { more = 0, less = 0 }, true
			for _, one in ipairs(open) do one.top = one.top or offset end
		end
		local function add_leaf(x, w, from, to, element, lay)
			--: is(x, Number); is(w, Number); is(from, Number); is(to, Number); is(element, Optional(Element)); is(lay, Function({}, { Placed }))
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
			local beside = markers
			markers = {}
			leaves[number] = { above = offset, x = x, w = w, around = containers, from = from, to = to, element = element, lay = function()
				local own = known or lay()
				if not known then
					known = own
					if #beside > 0 then put_markers(own, beside) end
				end
				return own
			end }
			offset = 0
		end
		local function take_markers()
			local own = markers
			markers = {}
			return own
		end

		local function add(box, x, wide, high, outside)
			--: is(box, Box); is(x, Number); is(wide, Number); is(high, Optional(Number)); is(outside, Style)
			local style, what = box.style, box.what
			if not box.is_own then
				if what.is == "lines" then
					local from, to = numbers(box)
					add_leaf(x, wide, from, to, nil, function()
						local own = inside(box, wide)
						own.x = x
						return own
					end)
				elseif what.is == "blocks" then for _, one in ipairs(what.all) do add(one, x, wide, high, outside) end else end
				return
			end
			local edges = placed.edges(style, wide)
			local across, down = edges.left + edges.right, edges.top + edges.bottom
			local left, right = style.margin_left and placed.at(style.margin_left, wide), style.margin_right and placed.at(style.margin_right, wide)
			local room = wide - (left or 0) - (right or 0)
			-- How wide it is.
			local w, h = room, 0
			local is_simple = left ~= nil and right ~= nil and not outside.is_centered_inside and not outside.is_rtl
			if what.is == "table" then
				-- Where it is may not depend on that, and it means to look at all that is in it.
				if not is_simple then w = table_layer().width(box, room) end
			elseif what.is == "replaced" then w, h = size_of(box, what, wide)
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
			if what.is == "replaced" then is_formula = what.kind == "formula" else end
			if is_formula and is_simple then at = at + max(0, free / 2) end

			join(margin, placed.at(style.margin_top, wide))
			local marker = box.marker
			if marker then
				local one = { marker = marker, edge = style.is_rtl and at + w or at, is_rtl = style.is_rtl }
				--: is(one, Waiting)
				markers[#markers + 1] = one
			end

			local height = style.height
			if height and height.percent ~= 0 and not high then height = nil end
			local is_whole = what.is == "table" or what.is == "replaced" or height ~= nil or style.least_h.px > 0 or style.least_h.percent > 0 and high ~= nil or style.most_h ~= nil or style.opacity < 1 or holds(style)
			if is_whole then
				local from, to = numbers(box)
				if what.is == "table" then
					add_leaf(at, w, from, to, box.element, function()
						local own = table_layer().lay(box, room)
						own.x, own.opacity = at, style.opacity
						return own
					end)
				elseif what.is == "replaced" then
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
					local beside = take_markers()
					local inner = flow_of({ bare(box) }, w - across, own_h and max(0, max(least, min(own_h, most)) - down) or nil, style, beside)
					for _, one in ipairs(beside) do one.edge = one.edge - at - edges.left end
					if #inner.leaves == 0 and not is_holding and down == 0 and least == 0 and (own_h or 0) == 0 then
						-- Nothing is in it: the margins above and below are one.
						for _, one in ipairs({ inner.lead, inner.trail }) do
							join(margin, one.more)
							join(margin, one.less)
						end
						join(margin, placed.at(style.margin_bottom, wide))
						return
					end
					local lead, trail = not is_holding and edges.top == 0, not is_holding and edges.bottom == 0
					if lead then
						join(margin, inner.lead.more)
						join(margin, inner.lead.less)
					end
					add_leaf(at, w, from, to, box.element, function()
						local content = place(inner, w - across, not lead, not trail)
						local tallest = max(least, min(own_h or content.h + down, most))
						local own = placed.new(at, 0, w, tallest)
						own.style, own.element, own.opacity, own.is_visible = style, box.element, style.opacity, style.is_visible
						own.is_cut = style.overflow_x ~= "visible" or style.overflow_y ~= "visible"
						content.x, content.y = edges.left, edges.top
						own.children[1] = content
						own.first, own.last = content.first and content.first + edges.top, content.last and content.last + edges.top
						return own
					end)
					if trail and not own_h then
						join(margin, inner.trail.more)
						join(margin, inner.trail.less)
					end
				end
				join(margin, placed.at(style.margin_bottom, wide))
				return
			end

			local container = { style = style, element = box.element, is_own = true, x = at, w = w, before = 0, after = 0, first = 0, last = 0 }
			--: is(container, Container)
			local mine = { container = container, top = nil, has_leaf = false }
			--: is(mine, Open)
			open[#open + 1] = mine
			-- The outermost one holds the margins of what's in it, but can be laid out piece by piece all the same.
			local is_root = box == boxed.root
			if edges.top > 0 or is_root then
				settle()
				offset = offset + edges.top
			end
			local inner_x, inner_w = at + edges.left, w - across
			if what.is == "lines" then
				local from, to = numbers(box)
				add_leaf(inner_x, inner_w, from, to, nil, function()
					local own = inside(box, inner_w)
					own.x = inner_x
					return own
				end)
			elseif what.is == "blocks" then for _, one in ipairs(what.all) do add(one, inner_x, inner_w, nil, style) end else end
			if marker and not mine.has_leaf then
				-- Nothing is in it, but it has its line all the same.
				local font = options.fonts.of(style.families, style.weight, style.is_italic)
				local metrics = font.metrics(properties.shown_size(style))
				local tallest = style.line_px or style.line_factor and style.line_factor * properties.shown_size(style) or metrics.ascent + metrics.descent + floor(metrics.gap + 0.5)
				add_leaf(inner_x, inner_w, huge, 0, nil, function()
					local own = placed.new(inner_x, 0, inner_w, tallest)
					own.first = metrics.ascent + floor((tallest - metrics.ascent - metrics.descent) / 2)
					return own
				end)
			end
			if edges.bottom > 0 or is_root or edges.top > 0 and not mine.has_leaf then
				if not mine.has_leaf then add_leaf(inner_x, inner_w, huge, 0, nil, function() return placed.new(inner_x, 0, inner_w, 0) end) else settle() end
				offset = offset + edges.bottom
			end
			container.after = offset
			if mine.has_leaf then flow.containers[#flow.containers + 1] = container end
			for i = #open, 1, -1 do
				if open[i] == mine then
					table.remove(open, i)
					break
				end
			end
			join(margin, placed.at(style.margin_bottom, wide))
		end
		--: is_function(add, { Box, Number, Number, Optional(Number), Style }, {})

		for _, one in ipairs(all) do add(one, 0, width, tall, around) end
		flow.below, flow.trail = offset, margin
		if not is_solid then flow.lead, flow.trail = margin, { more = 0, less = 0 } end
		return flow
	end
	--: is_function(flow_of, { List(Box), Number, Optional(Number), Style, List(Waiting) }, { Flow })

	-- All leaves of a flow in their places. has_lead, has_trail: whether the margins at its top and bottom are in it.
	function place(flow, width, has_lead, has_trail)
		--: is(flow, Flow); is(width, Number); is(has_lead, Boolean); is(has_trail, Boolean)
		local whole = placed.new(0, 0, width, 0)
		local y = has_lead and sum(flow.lead) or 0
		local widest = 0
		local shown = {}
		--: is(shown, Map(Container, Placed))
		for number, leaf in ipairs(flow.leaves) do
			y = y + leaf.above
			for _, one in ipairs(leaf.around) do
				if one.first == number then
					local own = placed.new(one.x, y - one.before, one.w, 0)
					own.style, own.element, own.is_visible = one.style, one.element, one.style.is_visible
					shown[one] = own
					whole.children[#whole.children + 1] = own
				end
			end
			local own = leaf.lay()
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
	--: is_function(place, { Flow, Number, Boolean, Boolean }, { Placed })

	-- What is in a box, laid out in a width: its margins are in it.
	function inside(box, width)
		--: is(box, Box); is(width, Number)
		local what = box.what
		if what.is == "lines" then
			local laid = read(box, what).lay(width)
			local own = placed.new(0, 0, width, laid.h)
			local content = { is = "lines", laid = laid, number = what.number, atoms = {} }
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
		local all = what.is == "blocks" and what.all or { box }
		--: is(all, List(Box))
		return place(flow_of(all, width, nil, box.style, {}), width, true, true)
	end
	--: is_function(inside, { Box, Number }, { Placed })

	-- The box of something that isn't made of text, or of what stands for it.
	function thing(box, what, w, h, avail)
		--: is(box, Box); is(what, boxes.Replaced); is(w, Number); is(h, Number); is(avail, Number)
		local style = box.style
		local own = placed.new(0, 0, w, h)
		local edges = placed.edges(style, avail)
		own.style, own.element, own.opacity, own.is_visible = style, box.element, style.opacity, style.is_visible
		own.content_x, own.content_y, own.content_w, own.content_h = edges.left, edges.top, w - edges.left - edges.right, h - edges.top - edges.bottom
		local marker = box.marker
		if marker then
			local font = options.fonts.of(style.families, style.weight, style.is_italic)
			local content = { is = "symbol", name = marker.symbol }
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
		local content = { is = "thing", kind = what.kind, element = what.element, label = what.label }
		--: is(content, placed.Thing)
		own.content = content
		if what.kind == "formula" then
			local laid = options.formula(what.element, style)
			own.first, own.last = edges.top + laid.ascent, edges.top + laid.ascent
		end
		return own
	end
	--: is_function(thing, { Box, boxes.Replaced, Number, Number, Number }, { Placed })

	-- What stands in a line like a letter.
	function atom_of(box)
		--: is(box, Box)
		local style, what = box.style, box.what
		local key = nil
		--: is(key, Optional(inline.Atom))
		local function lay(room)
			--: is(room, Number)
			local left, right, top, bottom = placed.at(style.margin_left, room), placed.at(style.margin_right, room), placed.at(style.margin_top, room), placed.at(style.margin_bottom, room)
			if box.marker then left, right, top, bottom = 0, 0, 0, 0 end
			local own = nil
			--: is(own, Optional(Placed))
			local is_flat = false
			if what.is == "replaced" then
				local w, h = size_of(box, what, room)
				own = thing(box, what, w, h, room)
				is_flat = what.kind ~= "formula" and not box.marker and #own.children == 0
			elseif what.is == "table" then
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
				local flow = flow_of({ held(box, w) }, w, nil, style, {})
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
			if what.is == "replaced" then is_check = what.kind == "check" else end
			return { w = offset.w, h = offset.h, baseline = is_check and offset.h - bottom or is_flat and offset.h or top + (own.last or own.h) }
		end
		--: is_function(lay, { Number }, { inline.Size })
		local atom = { widths = function() return block_widths(box) end, lay = lay }
		--: is(atom, inline.Atom)
		key = atom
		return atom
	end
	--: is_function(atom_of, { Box }, { inline.Atom })

	return {
		flow = function(width, height)
			--: is(width, Number); is(height, Number)
			return flow_of({ boxed.root }, width, height, boxed.root.style, {})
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
--: is_function(M.new, { boxes.Tree, Options }, { Layer })

return M
