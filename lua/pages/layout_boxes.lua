-- Where things are, once laid out: a tree of boxes with places. Only types and what everybody needs of edges.
local inline = require("pages.inline_formatting")
local properties = require("pages.properties")
local tree = require("pages.dom_tree")
local values = require("pages.css_values")

local M = {}

--: local Style = properties.Style
--: local Edge = properties.BorderSide
--: local Element = tree.Element
--: local Length = values.Length
-- number: which text of the page it is (pages.box_tree); 0: none that belongs to the document, such as the number of a list.
--: LinesIn = { discriminator = "lines", laid = inline.Laid, number = Number, atoms = Map(inline.AtomBit, Placed) }
-- kind, element, label: pages.box_tree'.
--: Thing = { discriminator = "thing", kind = OneOf("picture", "formula", "check", "nothing"), element = Element, label = String }
-- What stands before a list item, with y at the baseline.
--: Symbol = { discriminator = "symbol", name = String }
-- Lines of a table whose borders are one with those of its cells.
--: Line = { x = Number, y = Number, w = Number, h = Number, edge = Edge, color = Number, is_across = Boolean }
--: Rules = { discriminator = "rules", lines = List(Line) }
--: Content = OneOf(LinesIn, Thing, Symbol, Rules)
-- x, y: from the corner of what it is in. style: whose border, background and shadows are drawn around it; nil: none. fills: colors behind
-- all of it. content_x, content_y: where content begins, from its corner. has_top, has_bottom: whether it really begins and ends here, or
-- goes on.
-- is_cut: nothing in it is shown outside of its border. first, last: the baselines of its first and last line. element: whose box it is.
--: Placed = { x = Number, y = Number, w = Number, h = Number, style = Optional(Style), fills = List(Number), element = Optional(Element), content = Optional(Content), content_x = Number, content_y = Number, content_w = Number, content_h = Number, children = List(Placed), has_top = Boolean, has_bottom = Boolean, is_cut = Boolean, opacity = Number, first = Optional(Number), last = Optional(Number), is_visible = Boolean }

--: Edges = { top = Number, right = Number, bottom = Number, left = Number }

function M.new(x, y, w, h)
	--: is(x, Number); is(y, Number); is(w, Number); is(h, Number)
	--: returns(Placed)
	return { x = x, y = y, w = w, h = h, style = nil, fills = {}, element = nil, content = nil, content_x = 0, content_y = 0, content_w = w, content_h = h, children = {}, has_top = true, has_bottom = true, is_cut = false, opacity = 1, first = nil, last = nil,
		is_visible = true }
end

function M.get_used_border_width(edge)
	--: is(edge, Edge)
	--: returns(Number)
	return (edge.style == "none" or edge.style == "hidden") and 0 or edge.width
end

function M.resolve_length(length, of)
	--: is(length, Optional(Length)); is(of, Number)
	--: returns(Number)
	if not length then return 0 end
	-- As much room as it wants is no size that something could be a part of.
	return length.percentage == 0 and length.px or length.px + length.percentage * of / 100
end

-- Border and padding. of: what percentages are of.
function M.edges(style, of)
	--: is(style, Style); is(of, Number)
	--: returns(Edges)
	return { top = M.get_used_border_width(style.border_top) + math.max(0, M.resolve_length(style.padding_top, of)), right = M.get_used_border_width(style.border_right) + math.max(0, M.resolve_length(style.padding_right, of)),
		bottom = M.get_used_border_width(style.border_bottom) + math.max(0, M.resolve_length(style.padding_bottom, of)), left = M.get_used_border_width(style.border_left) + math.max(0, M.resolve_length(style.padding_left, of)) }
end

return M
