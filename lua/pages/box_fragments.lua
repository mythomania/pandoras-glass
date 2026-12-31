-- The fragment tree that layout produces from the box tree: boxes with positions and sizes, in CSS pixels.
local inline_formatting = require("pages.inline_formatting")
local properties = require("pages.properties")
local dom_tree = require("pages.dom_tree")
local values = require("pages.css_values")

local M = {}

--: local Style = properties.Style
--: local BorderSide = properties.BorderSide
--: local Element = dom_tree.Element
--: local Length = values.Length
-- text_block_index: in BoxTree.text_blocks, or 0 for text that isn't part of the document, such as a list marker.
--: InlineFragments = { discriminator = "inline", inline_layout = inline_formatting.InlineLayout, text_block_index = Number, fragments_by_atomic_inline = Map(inline_formatting.AtomicInlineFragment, BoxFragment) }
-- See ReplacedElement in pages.box_tree.
--: ReplacedContent = { discriminator = "replaced", replaced_kind = OneOf("picture", "formula", "checkbox", "empty"), element = Element, label = String }
-- The marker of a list item, with its origin on the baseline. symbol: as in Marker of pages.box_tree.
--: MarkerSymbol = { discriminator = "marker_symbol", symbol = String }
-- A piece of a table's border in the collapsing borders model.
--: CollapsedBorder = { x = Number, y = Number, width = Number, height = Number, border_side = BorderSide, color = Number, is_horizontal = Boolean }
--: CollapsedBorders = { discriminator = "collapsed_borders", borders = List(CollapsedBorder) }
--: Content = OneOf(InlineFragments, ReplacedContent, MarkerSymbol, CollapsedBorders)
-- x, y: of the border box's top left corner, relative to the parent. style: nil if no box decorations are drawn. table_background_colors:
-- those of the column group, column, row group and row behind a cell, in painting order.
-- content_x, content_y: relative to this fragment. has_top_edge, has_bottom_edge: false if the box continues in another fragment there.
-- clips_overflow: at the padding edge. first_baseline, last_baseline: from the top, or nil if there's no line box.
--: BoxFragment = { x = Number, y = Number, width = Number, height = Number, style = Optional(Style), table_background_colors = List(Number), element = Optional(Element), content = Optional(Content), content_x = Number, content_y = Number, content_width = Number, content_height = Number, children = List(BoxFragment), has_top_edge = Boolean, has_bottom_edge = Boolean, clips_overflow = Boolean, opacity = Number, first_baseline = Optional(Number), last_baseline = Optional(Number), is_visible = Boolean }

--: EdgeWidths = { top = Number, right = Number, bottom = Number, left = Number }

function M.create(x, y, width, height)
	--: is(x, Number); is(y, Number); is(width, Number); is(height, Number)
	--: returns(BoxFragment)
	return { x = x, y = y, width = width, height = height, style = nil, table_background_colors = {}, element = nil, content = nil, content_x = 0, content_y = 0, content_width = width, content_height = height, children = {}, has_top_edge = true, has_bottom_edge = true, clips_overflow = false, opacity = 1, first_baseline = nil, last_baseline = nil,
		is_visible = true }
end

function M.get_used_border_width(border_side)
	--: is(border_side, BorderSide)
	--: returns(Number)
	return (border_side.style == "none" or border_side.style == "hidden") and 0 or border_side.width
end

function M.resolve_length(length, percentage_base)
	--: is(length, Optional(Length)); is(percentage_base, Number)
	--: returns(Number)
	if not length then return 0 end
	-- percentage_base can be infinite.
	return length.percentage == 0 and length.px or length.px + length.percentage * percentage_base / 100
end

-- percentage_base: the width of the containing block, also for the top and bottom.
function M.get_border_and_padding(style, percentage_base)
	--: is(style, Style); is(percentage_base, Number)
	--: returns(EdgeWidths)
	return { top = M.get_used_border_width(style.border_top) + math.max(0, M.resolve_length(style.padding_top, percentage_base)), right = M.get_used_border_width(style.border_right) + math.max(0, M.resolve_length(style.padding_right, percentage_base)),
		bottom = M.get_used_border_width(style.border_bottom) + math.max(0, M.resolve_length(style.padding_bottom, percentage_base)), left = M.get_used_border_width(style.border_left) + math.max(0, M.resolve_length(style.padding_left, percentage_base)) }
end

return M
